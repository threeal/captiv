import Foundation
import Testing

@testable import CaptivKit

private let storedCamera = RecordingInfo.Camera(
  placement: CameraPlacement(x: 0, y: 1, width: 0.3), mirrored: true)

/// Info of a recording whose console started at the given second and whose player started at the given second, with
/// the given camera.
private func info(
  console: TimeInterval? = nil, player: TimeInterval? = nil,
  camera: RecordingInfo.Camera? = storedCamera
) -> RecordingInfo {
  RecordingInfo(
    startedAt: Date(timeIntervalSince1970: 0),
    console: console.map(RecordingInfo.Console.init(start:)),
    player: player.map { RecordingInfo.Player(start: $0, camera: camera) })
}

/// A recording with the given info, its folder holding the movies the info names.
private func recording(_ info: RecordingInfo) throws -> Recording {
  var fileNames: Set<String> = []
  if info.console != nil {
    fileNames.insert("console.mov")
  }
  if info.player != nil {
    fileNames.insert("player.mov")
  }
  return try #require(
    Recording(
      folder: RecordingFolder(
        name: "2026-12-13-21-04-11-482", fileNames: fileNames, info: info.jsonData())))
}

private let consoleMovie = LoadedMovie(duration: 60, aspectRatio: 16 / 9, hasSound: true)
private let playerMovie = LoadedMovie(duration: 59, aspectRatio: 4 / 3, hasSound: false)
private let microphoneMovie = LoadedMovie(duration: 59, aspectRatio: nil, hasSound: true)

@Test func timelineStartsAsTheFirstMovieStartsAndEndsAsTheLastEnds() {
  let timeline = RecordingTimeline(
    info: info(console: 0.25, player: -0.5),
    movies: LoadedMovies(console: consoleMovie, player: playerMovie))
  #expect(timeline.consoleOffset == 0.75)
  #expect(timeline.playerOffset == 0)
  #expect(timeline.length == 60.75)
  #expect(timeline.movieTimes(at: 0.5) == MovieTimes(console: -0.25, player: 0.5))
}

@Test func timelineShiftsThePlayersMovie() {
  let timeline = RecordingTimeline(
    info: info(console: 0, player: 0.5),
    movies: LoadedMovies(console: consoleMovie, player: playerMovie), playerShift: -1)
  #expect(timeline.consoleOffset == 0.5)
  #expect(timeline.playerOffset == 0)
  #expect(timeline.length == 60.5)
}

@Test func playerShiftsThePlayersMovieAndKeepsItForTheRecording() async throws {
  let clock = FakeClock()
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie, player: playerMovie))
  let recording = try recording(info(console: 0, player: 0))
  let preferences = InMemoryPlaybackPreferences()
  preferences.setPlayerShift(0.02, of: recording.id)
  let recordingPlayer = RecordingPlayer(
    recording: recording, playback: playback, preferences: preferences, now: clock.now)
  recordingPlayer.shiftPlayerEarlier()
  #expect(recordingPlayer.playerShift == 0.02)
  #expect(!recordingPlayer.canShiftPlayer)

  await recordingPlayer.load()
  #expect(recordingPlayer.canShiftPlayer)
  #expect(recordingPlayer.timeline?.playerOffset == 0.02)
  recordingPlayer.seek(to: 10)
  for _ in 0..<5 {
    recordingPlayer.shiftPlayerEarlier()
  }
  #expect(recordingPlayer.playerShift == -0.03)
  #expect(preferences.playerShift(of: recording.id) == -0.03)
  #expect(recordingPlayer.timeline?.consoleOffset == 0.03)
  #expect(recordingPlayer.currentTime == 10)
  #expect(abs((playback.paused.last?.console ?? 0) - 9.97) < 1e-9)
  #expect(playback.paused.last?.player == 10)

  recordingPlayer.shiftPlayerLater()
  #expect(recordingPlayer.playerShift == -0.02)
  let reopened = RecordingPlayer(recording: recording, playback: playback, preferences: preferences)
  #expect(reopened.playerShift == -0.02)
}

@Test func playerCanShiftOnlyWithBothMovies() async throws {
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0)),
    playback: FakeRecordingPlayback(LoadedMovies(console: consoleMovie)))
  await recordingPlayer.load()
  #expect(!recordingPlayer.canShiftPlayer)
}

@Test func timelineLeavesOutMoviesNotLoaded() {
  let timeline = RecordingTimeline(
    info: info(console: 0.25, player: -0.5), movies: LoadedMovies(console: consoleMovie))
  #expect(timeline.consoleOffset == 0)
  #expect(timeline.playerOffset == nil)
  #expect(timeline.length == 60)
  #expect(timeline.movieTimes(at: 2) == MovieTimes(console: 2))

  let empty = RecordingTimeline(info: info(console: 0), movies: LoadedMovies(player: playerMovie))
  #expect(empty.length == 0)
  #expect(empty.movieTimes(at: 0) == MovieTimes())
}

@Test func playerLoadsBothMoviesAndShowsTheStartWithTheCameraAsItWas() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie, player: playerMovie))
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0, player: 0.5)), playback: playback)
  #expect(recordingPlayer.length == 0)
  await recordingPlayer.load()
  #expect(playback.loaded.map(\.console) == ["Captiv/2026-12-13-21-04-11-482/console.mov"])
  #expect(playback.loaded.map(\.player) == ["Captiv/2026-12-13-21-04-11-482/player.mov"])
  #expect(playback.mirrored == [true])
  #expect(playback.paused == [MovieTimes(console: 0, player: -0.5)])
  #expect(recordingPlayer.length == 60)
  #expect(recordingPlayer.consoleAspectRatio == consoleMovie.aspectRatio)
  #expect(recordingPlayer.screenAspectRatio == consoleMovie.aspectRatio)
  #expect(recordingPlayer.cameraAspectRatio == playerMovie.aspectRatio)
  #expect(recordingPlayer.cameraPlacement == storedCamera.placement)
  #expect(recordingPlayer.consolePreview is BlankVideoPreview)
  #expect(recordingPlayer.playerPreview is BlankVideoPreview)
}

@Test func cameraSitsOnAnEmptyScreenWithoutTheConsole() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(player: playerMovie))
  let recordingPlayer = RecordingPlayer(
    recording: try recording(
      info(
        player: 0,
        camera: RecordingInfo.Camera(
          placement: .standard, mirrored: false))), playback: playback)
  await recordingPlayer.load()
  #expect(playback.mirrored == [false])
  #expect(recordingPlayer.consoleAspectRatio == nil)
  #expect(recordingPlayer.screenAspectRatio == RecordingPlayer.emptyScreenAspectRatio)
  #expect(recordingPlayer.cameraAspectRatio == playerMovie.aspectRatio)
  #expect(recordingPlayer.cameraPlacement == .standard)
}

@Test func microphoneAloneShowsNoCamera() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie, player: microphoneMovie))
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0, player: 0, camera: nil)), playback: playback)
  await recordingPlayer.load()
  #expect(playback.mirrored == [false])
  #expect(recordingPlayer.cameraAspectRatio == nil)
}

@Test func playerDoesNothingBeforeItLoads() throws {
  let playback = FakeRecordingPlayback()
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0)), playback: playback)
  recordingPlayer.togglePlaying()
  recordingPlayer.seek(to: 5)
  #expect(!recordingPlayer.isPlaying)
  #expect(playback.played.isEmpty)
  #expect(playback.paused.isEmpty)
}

@Test func scrubbingWhilePlayingHoldsStillAndPlaysOnOnceItEnds() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie))
  let clock = FakeClock()
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0)), playback: playback, now: clock.now)
  await recordingPlayer.load()
  recordingPlayer.togglePlaying()
  clock.advance(by: 2.1)

  recordingPlayer.scrub(true)
  #expect(!recordingPlayer.isPlaying)
  #expect(recordingPlayer.showsPlaying)
  #expect(abs((playback.paused.last?.console ?? 0) - 2) < 0.000_001)
  recordingPlayer.seek(to: 30)
  recordingPlayer.seek(to: 40)
  clock.advance(by: 5)
  #expect(recordingPlayer.currentTime == 40)
  #expect(playback.played.count == 1)
  #expect(playback.paused.last == MovieTimes(console: 40))

  recordingPlayer.scrub(false)
  #expect(recordingPlayer.isPlaying)
  #expect(recordingPlayer.showsPlaying)
  #expect(playback.played.last?.times == MovieTimes(console: 40))
}

@Test func scrubbingWhilePausedStaysPaused() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie))
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0)), playback: playback)
  await recordingPlayer.load()
  recordingPlayer.scrub(true)
  recordingPlayer.seek(to: 10)
  recordingPlayer.scrub(false)
  #expect(!recordingPlayer.showsPlaying)
  #expect(playback.played.isEmpty)
  #expect(playback.paused.last == MovieTimes(console: 10))
}

@Test func playingKeepsTimeFromWhenItStartsUntilPaused() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie, player: playerMovie))
  let clock = FakeClock()
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0, player: 0.5)), playback: playback, now: clock.now)
  await recordingPlayer.load()

  recordingPlayer.togglePlaying()
  #expect(recordingPlayer.isPlaying)
  #expect(playback.played.map(\.times) == [MovieTimes(console: 0, player: -0.5)])
  #expect(playback.played.map(\.start) == [clock.date.addingTimeInterval(0.1)])
  clock.advance(by: 0.05)
  #expect(recordingPlayer.currentTime == 0)
  clock.advance(by: 2.05)
  #expect(abs(recordingPlayer.currentTime - 2) < 0.000_001)

  recordingPlayer.togglePlaying()
  #expect(!recordingPlayer.isPlaying)
  clock.advance(by: 10)
  #expect(abs(recordingPlayer.currentTime - 2) < 0.000_001)
}

@Test func seekingAndSkippingStayWithinTheRecording() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie))
  let clock = FakeClock()
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0)), playback: playback, now: clock.now)
  await recordingPlayer.load()

  recordingPlayer.seek(to: 30)
  #expect(recordingPlayer.currentTime == 30)
  recordingPlayer.skipForward()
  #expect(recordingPlayer.currentTime == 35)
  recordingPlayer.skipBackward()
  recordingPlayer.skipBackward()
  #expect(recordingPlayer.currentTime == 25)
  recordingPlayer.seek(to: -3)
  #expect(recordingPlayer.currentTime == 0)
  recordingPlayer.seek(to: 100)
  #expect(recordingPlayer.currentTime == 60)
  #expect(!recordingPlayer.isPlaying)

  recordingPlayer.seek(to: 10)
  recordingPlayer.togglePlaying()
  recordingPlayer.seek(to: 40)
  #expect(recordingPlayer.isPlaying)
  #expect(playback.played.map(\.times) == [MovieTimes(console: 10), MovieTimes(console: 40)])
}

@Test func playingStopsAtTheEndAndStartsOverFromThere() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie))
  let clock = FakeClock()
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0)), playback: playback, now: clock.now)
  await recordingPlayer.load()
  recordingPlayer.update()
  #expect(playback.paused.count == 1)

  recordingPlayer.seek(to: 59)
  recordingPlayer.togglePlaying()
  clock.advance(by: 0.6)
  recordingPlayer.update()
  #expect(recordingPlayer.isPlaying)
  clock.advance(by: 1)
  #expect(recordingPlayer.currentTime == 60)
  recordingPlayer.update()
  #expect(!recordingPlayer.isPlaying)
  #expect(playback.paused.last == MovieTimes(console: 60))

  recordingPlayer.togglePlaying()
  #expect(playback.played.last?.times == MovieTimes(console: 0))
}

@Test func stoppingLetsGoOfTheMovies() async throws {
  let playback = FakeRecordingPlayback(LoadedMovies(console: consoleMovie))
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0)), playback: playback)
  await recordingPlayer.load()
  recordingPlayer.togglePlaying()
  recordingPlayer.stop()
  #expect(!recordingPlayer.isPlaying)
  #expect(playback.stops == 1)
}

@Test func playerTellsWhichMoviesHaveSound() async throws {
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0, player: 0)),
    playback: FakeRecordingPlayback(LoadedMovies(console: consoleMovie, player: playerMovie)))
  #expect(!recordingPlayer.hasConsoleSound)
  #expect(!recordingPlayer.hasPlayerSound)
  await recordingPlayer.load()
  #expect(recordingPlayer.hasConsoleSound)
  #expect(!recordingPlayer.hasPlayerSound)
}

@Test func levelsFollowTheMoviesWhilePlayingAndFallSilentWhilePaused() async throws {
  let playback = FakeRecordingPlayback(
    LoadedMovies(console: consoleMovie, player: microphoneMovie))
  playback.consoleDecibels = 0
  playback.playerDecibels = -25
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0, player: 0, camera: nil)), playback: playback,
    now: FakeClock().now)
  await recordingPlayer.load()
  #expect(recordingPlayer.consoleLevels == AudioLevels.silent)
  recordingPlayer.sampleConsoleLevel()
  recordingPlayer.samplePlayerLevel()
  #expect(recordingPlayer.consoleLevels.last == 0)
  #expect(recordingPlayer.playerLevels.last == 0)

  recordingPlayer.togglePlaying()
  recordingPlayer.sampleConsoleLevel()
  recordingPlayer.samplePlayerLevel()
  #expect(recordingPlayer.consoleLevels.last == 1)
  #expect(recordingPlayer.playerLevels.last == 0.5)
  #expect(recordingPlayer.consoleLevels.count == AudioLevels.count)
}

@Test func cameraMovesWithoutChangingTheInfo() async throws {
  let recordingPlayer = RecordingPlayer(
    recording: try recording(info(console: 0, player: 0)),
    playback: FakeRecordingPlayback(LoadedMovies(console: consoleMovie, player: playerMovie)))
  await recordingPlayer.load()
  let moved = CameraPlacement(x: 0.5, y: 0.5, width: 0.4)
  recordingPlayer.placeCamera(moved)
  #expect(recordingPlayer.cameraPlacement == moved)
  #expect(recordingPlayer.recording.info.player?.camera?.placement == storedCamera.placement)
}
