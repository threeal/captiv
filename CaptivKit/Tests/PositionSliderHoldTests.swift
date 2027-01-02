import Foundation
import Testing

@testable import CaptivKit

@Test func holdingThePositionSliderHoldsTheControlsAndThePlayer() async throws {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  let recording = try #require(
    Recording(
      folder: RecordingFolder(
        name: "2026-12-13-21-04-11-482", fileNames: ["console.mov"],
        info: RecordingInfo(
          startedAt: Date(timeIntervalSince1970: 0), console: RecordingInfo.Console(start: 0)
        ).jsonData())))
  let player = RecordingPlayer(
    recording: recording,
    playback: FakeRecordingPlayback(
      LoadedMovies(console: LoadedMovie(duration: 60, aspectRatio: 16 / 9, hasSound: true))))
  await player.load()
  player.togglePlaying()
  let hold = PositionSliderHold(controls: controls, player: player)

  hold.hold(true)
  #expect(controls.isHeld)
  #expect(!player.isPlaying)
  #expect(player.showsPlaying)

  hold.hold(false)
  #expect(!controls.isHeld)
  #expect(player.isPlaying)
}
