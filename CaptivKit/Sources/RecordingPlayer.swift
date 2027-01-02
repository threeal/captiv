import Foundation
import Observation

/// Plays a recording back as it looked while monitoring: the console's movie as the picture and the player's movie as
/// the camera on it, placed and mirrored as the recording's info says, both kept in step on one timeline. Without the
/// console's picture, the camera sits on an empty screen of the console's usual shape, like a stream without a picture.
///
/// The player's movie, camera and microphone together, can play earlier or later than recorded, such as to line up the
/// console's sound the microphone picked up with the console's own, kept as a preference for the recording apart from
/// its info. The camera starts where the info places it and can be moved from there, without changing the info. It
/// starts paused at the beginning once its movies load. Playing stops at the end, and playing again from there starts
/// over. While scrubbing, it holds still at each position it moves to, and plays on from the last once scrubbing ends
/// if it was playing before. It tracks
/// the recent levels of each movie's sound while playing, falling silent while paused.
@Observable
public final class RecordingPlayer {
  /// The shape of the empty screen the camera sits on without the console's picture: the console's usual 16:9.
  public static let emptyScreenAspectRatio = 16.0 / 9.0

  /// How many seconds a skip moves back or forward.
  public static let skipInterval: TimeInterval = 5

  /// How many seconds each step shifting the player's movie moves it.
  public static let playerShiftStep: TimeInterval = 0.01

  /// How far ahead, in seconds, playing is scheduled to start, giving both movies time to reach where they start from,
  /// so they start together.
  static let startDelay: TimeInterval = 0.1

  public let recording: Recording

  /// The movies once loaded, or nil before then.
  public private(set) var movies: LoadedMovies?

  /// The movies' timeline once loaded, or nil before then.
  public private(set) var timeline: RecordingTimeline?

  public private(set) var isPlaying = false

  /// How many seconds later than recorded the player's movie plays, negative for earlier.
  public private(set) var playerShift: TimeInterval

  /// Whether scrubbing holds playing still, to play on once it ends.
  private var playsAfterScrubbing = false

  /// The recent levels of the console's sound, oldest first, each from 0 for silence to 1 for full scale.
  public private(set) var consoleLevels = AudioLevels.silent

  /// The recent levels of the player's sound, like ``consoleLevels``.
  public private(set) var playerLevels = AudioLevels.silent

  /// Where the camera was moved to, if it was.
  private var movedCameraPlacement: CameraPlacement?

  /// The time on the timeline playing last started from or stopped at.
  private var anchorTime: TimeInterval = 0

  /// When playing last started from ``anchorTime``.
  private var anchorDate = Date.distantPast

  private let playback: any RecordingPlayback
  private let preferences: any PlaybackPreferences
  private let now: () -> Date

  /// A player of the given recording through the given playback, shifting its player's movie as the given preferences
  /// keep, telling the time by the given clock.
  public init(
    recording: Recording, playback: any RecordingPlayback,
    preferences: any PlaybackPreferences = InMemoryPlaybackPreferences(),
    now: @escaping () -> Date = Date.init
  ) {
    self.recording = recording
    self.playback = playback
    self.preferences = preferences
    self.now = now
    playerShift = preferences.playerShift(of: recording.id)
  }

  public var consolePreview: any VideoPreview {
    playback.consolePreview
  }

  public var playerPreview: any VideoPreview {
    playback.playerPreview
  }

  /// The shape of the console's picture, or nil when it doesn't show, not being loaded or having no picture.
  public var consoleAspectRatio: Double? {
    movies?.console?.aspectRatio
  }

  /// The shape of the camera's picture, or nil when it doesn't show, not being loaded, having no picture, or the
  /// player's movie having only the microphone.
  public var cameraAspectRatio: Double? {
    recording.info.player?.camera == nil ? nil : movies?.player?.aspectRatio
  }

  /// The shape of the screen the camera sits on: the console's picture, or an empty one without it.
  public var screenAspectRatio: Double {
    consoleAspectRatio ?? Self.emptyScreenAspectRatio
  }

  /// Where the camera sits on the screen, where it was moved to or else where the info places it, or nil when the
  /// recording has no camera.
  public var cameraPlacement: CameraPlacement? {
    movedCameraPlacement ?? recording.info.player?.camera?.placement
  }

  /// Whether the console's movie is loaded and has sound.
  public var hasConsoleSound: Bool {
    movies?.console?.hasSound == true
  }

  /// Whether the player's movie is loaded and has sound.
  public var hasPlayerSound: Bool {
    movies?.player?.hasSound == true
  }

  /// Whether the player's movie can play earlier or later, both movies being loaded.
  public var canShiftPlayer: Bool {
    movies?.console != nil && movies?.player != nil
  }

  /// Whether to show it as playing: playing, or held still by scrubbing to play on once it ends.
  public var showsPlaying: Bool {
    isPlaying || playsAfterScrubbing
  }

  /// How long the recording plays, in seconds, which is 0 until it loads.
  public var length: TimeInterval {
    timeline?.length ?? 0
  }

  /// Where playing is on the timeline now, in seconds.
  public var currentTime: TimeInterval {
    guard isPlaying else { return anchorTime }
    return min(max(anchorTime + now().timeIntervalSince(anchorDate), anchorTime), length)
  }

  /// Loads the movies, mirroring the camera as it was, and shows them at the start.
  public func load() async {
    let movies = await playback.load(console: recording.consolePath, player: recording.playerPath)
    self.movies = movies
    timeline = RecordingTimeline(info: recording.info, movies: movies, playerShift: playerShift)
    playback.mirrorPlayer(recording.info.player?.camera?.mirrored ?? false)
    pause(at: 0)
  }

  /// Moves the camera to the given placement, for as long as this plays the recording.
  public func placeCamera(_ placement: CameraPlacement) {
    movedCameraPlacement = placement
  }

  /// Pauses while playing, or plays while paused, starting over once at the end.
  public func togglePlaying() {
    if isPlaying {
      pause(at: currentTime)
    } else {
      play(from: currentTime < length ? currentTime : 0)
    }
  }

  /// Moves to the given time on the timeline, within it, still playing or paused as before.
  public func seek(to time: TimeInterval) {
    let time = min(max(time, 0), length)
    if isPlaying {
      play(from: time)
    } else {
      pause(at: time)
    }
  }

  /// Plays the player's movie a ``playerShiftStep`` earlier, staying where playing is.
  public func shiftPlayerEarlier() {
    shiftPlayer(by: -Self.playerShiftStep)
  }

  /// Plays the player's movie a ``playerShiftStep`` later, staying where playing is.
  public func shiftPlayerLater() {
    shiftPlayer(by: Self.playerShiftStep)
  }

  /// Holds still while the given value says scrubbing, such as by holding the slider, and plays on from where it is
  /// once scrubbing ends if it was playing before.
  public func scrub(_ isScrubbing: Bool) {
    if isScrubbing {
      guard isPlaying else { return }
      playsAfterScrubbing = true
      pause(at: currentTime)
    } else if playsAfterScrubbing {
      playsAfterScrubbing = false
      play(from: currentTime)
    }
  }

  /// Moves back by ``skipInterval``.
  public func skipBackward() {
    seek(to: currentTime - Self.skipInterval)
  }

  /// Moves forward by ``skipInterval``.
  public func skipForward() {
    seek(to: currentTime + Self.skipInterval)
  }

  /// Stops at the end once playing reaches it.
  public func update() {
    if isPlaying && currentTime >= length {
      pause(at: length)
    }
  }

  /// Reads the console's level now while playing, or silence while paused, adding it to ``consoleLevels`` and dropping
  /// the oldest.
  public func sampleConsoleLevel() {
    consoleLevels = AudioLevels.adding(
      isPlaying ? playback.consoleLevel.level() : nil, to: consoleLevels)
  }

  /// Reads the player's level now, like ``sampleConsoleLevel()``.
  public func samplePlayerLevel() {
    playerLevels = AudioLevels.adding(
      isPlaying ? playback.playerLevel.level() : nil, to: playerLevels)
  }

  /// Stops playing and lets go of the movies.
  public func stop() {
    isPlaying = false
    playback.stop()
  }

  /// Plays the player's movie the given number of seconds later, or earlier when negative, keeping the shift for the
  /// recording, and staying where playing is.
  private func shiftPlayer(by step: TimeInterval) {
    guard let movies else { return }
    let time = currentTime
    playerShift = ((playerShift + step) * 1_000).rounded() / 1_000
    preferences.setPlayerShift(playerShift, of: recording.id)
    timeline = RecordingTimeline(info: recording.info, movies: movies, playerShift: playerShift)
    seek(to: time)
  }

  private func play(from time: TimeInterval) {
    guard let timeline else { return }
    let start = now().addingTimeInterval(Self.startDelay)
    playback.play(from: timeline.movieTimes(at: time), at: start)
    anchorTime = time
    anchorDate = start
    isPlaying = true
  }

  private func pause(at time: TimeInterval) {
    guard let timeline else { return }
    playback.pause(at: timeline.movieTimes(at: time))
    anchorTime = time
    isPlaying = false
  }
}
