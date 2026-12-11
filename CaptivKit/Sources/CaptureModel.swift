import Observation

/// Selects an audio and a video input and plays them until stopped, keeping the Mac awake while either plays and tracking the audio's recent levels.
///
/// Neither kind plays until ``checkAccess()`` finds its access allowed: microphone access for audio and camera access for video.
@Observable
public final class CaptureModel {
  /// The inputs playing together, compared to tell playback only when they change.
  private struct PlayingInputs: Equatable {
    var audioID: String?
    var videoID: String?
  }

  /// How many recent levels ``levels`` keeps.
  static let levelCount = 24

  /// The level, in dB, shown as silence; anything quieter is shown the same.
  static let silentDecibels: Float = -50

  public let audio: InputSelection
  public let video: InputSelection

  /// Shows the playing video input.
  public let preview: any VideoPreview

  /// Whether the selected inputs play, which they do from launch until stopped.
  public private(set) var isPlaying = true

  /// Whether microphone access is allowed, or nil until ``checkAccess()`` has asked.
  public private(set) var hasMicrophoneAccess: Bool?

  /// Whether camera access is allowed, or nil until ``checkAccess()`` has asked.
  public private(set) var hasCameraAccess: Bool?

  /// The recent levels of the playing audio input, oldest first, each from 0 for silence to 1 for full scale.
  public private(set) var levels = Array(repeating: 0.0, count: levelCount)

  /// Whether there's an audio input to pick, with microphone access not denied.
  public var canPlayAudio: Bool {
    hasMicrophoneAccess != false && !audio.inputs.isEmpty
  }

  /// Whether there's a video input to pick, with camera access not denied.
  public var canPlayVideo: Bool {
    hasCameraAccess != false && !video.inputs.isEmpty
  }

  @ObservationIgnored private var playing = PlayingInputs()

  private let playback: any CapturePlayback
  private let levelSource: any AudioLevelSource
  private let sleepBlocker: any SleepBlocker
  private let microphoneAccess: any CaptureAccess
  private let cameraAccess: any CaptureAccess

  public init(
    audioInputs: any CaptureInputProvider,
    videoInputs: any CaptureInputProvider,
    playback: any CapturePlayback,
    preview: any VideoPreview,
    levels levelSource: any AudioLevelSource,
    sleepBlocker: any SleepBlocker,
    microphoneAccess: any CaptureAccess,
    cameraAccess: any CaptureAccess
  ) {
    audio = InputSelection(provider: audioInputs)
    video = InputSelection(provider: videoInputs)
    self.playback = playback
    self.preview = preview
    self.levelSource = levelSource
    self.sleepBlocker = sleepBlocker
    self.microphoneAccess = microphoneAccess
    self.cameraAccess = cameraAccess
    audio.onChange = { [weak self] in self?.updatePlayback() }
    video.onChange = { [weak self] in self?.updatePlayback() }
  }

  /// Asks for microphone and camera access, then plays or stops each kind of input to match the answers.
  ///
  /// The user is only asked the first time. Afterwards, the answers stay the same until Captiv is reopened, since macOS has it reopened whenever its access changes in System Settings.
  public func checkAccess() async {
    hasMicrophoneAccess = await microphoneAccess.requestAccess()
    hasCameraAccess = await cameraAccess.requestAccess()
    updatePlayback()
  }

  /// Lists the audio and video inputs again, selects the default of each, and plays them.
  public func refresh() {
    audio.refresh()
    video.refresh()
    updatePlayback()
  }

  /// Lists the audio and video inputs again each time one connects or disconnects, until the calling task is cancelled.
  public func watchInputs() async {
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await self.audio.watch() }
      group.addTask { await self.video.watch() }
    }
  }

  /// Resumes playing the selected inputs, or stops them while keeping them selected.
  public func setPlaying(_ playing: Bool) {
    isPlaying = playing
    updatePlayback()
  }

  /// Reads the playing audio input's level now, adding it to ``levels`` and dropping the oldest.
  public func sampleLevel() {
    let decibels = levelSource.level() ?? Self.silentDecibels
    let level = Double(1 - min(max(decibels / Self.silentDecibels, 0), 1))
    levels = Array(levels.dropFirst()) + [level]
  }

  /// Plays each selected input whose access is allowed, unless stopped, and keeps the Mac awake while any plays.
  private func updatePlayback() {
    var next = PlayingInputs()
    if isPlaying {
      next.audioID = hasMicrophoneAccess == true ? audio.selectedID : nil
      next.videoID = hasCameraAccess == true ? video.selectedID : nil
    }
    guard next != playing else { return }
    playing = next
    playback.play(audioInputID: next.audioID, videoInputID: next.videoID)
    sleepBlocker.setBlocking(next.audioID != nil || next.videoID != nil)
  }
}
