import AppKit
import SwiftUI
import Testing

@testable import CaptivKit

/// Lets a shown view lay out and start its tasks.
@MainActor private func settle(for duration: Duration = .milliseconds(200)) async {
  try? await Task.sleep(for: duration)
}

/// Shows Captiv's window of the given model in its default size while the given action runs, letting it settle before
/// and after.
///
/// It's drawn so that each state's view code runs, while what's drawn follows from the model, which its own tests
/// check, since a view in a test can't be read back like the UI tests read the app.
@MainActor private func show(
  _ model: CaptureModel,
  recordings: RecordingLibrary = RecordingLibrary(
    store: SampleRecordings(), playback: SilentRecordingPlayback()),
  screenshots: ScreenshotLibrary = ScreenshotLibrary(store: SampleScreenshots()),
  controls: ControlsVisibility = ControlsVisibility(hideDelay: .seconds(60)),
  page: ContentView.Page = .capture,
  while action: (NSWindow) async -> Void
) async {
  let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 960, height: 540),
    styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
  window.isReleasedWhenClosed = false
  window.contentView = NSHostingView(
    rootView: ContentView(
      model: model, recordings: recordings, screenshots: screenshots, controls: controls,
      page: page))
  window.orderFront(nil)
  await settle()
  await action(window)
  await settle()
  window.close()
}

@MainActor @Test func setupWithoutInputsIsDrawn() async {
  await show(makeStandInModel()) { _ in }
}

@MainActor @Test func setupWithEveryInputSelectedIsDrawn() async {
  let model = makeStandInModel(
    audioInputs: "Capture Card,MacBook Air Microphone",
    videoInputs: "Capture Card,FaceTime HD Camera")
  await show(model) { _ in
    model.camera.select("FaceTime HD Camera")
    model.microphone.select("MacBook Air Microphone")
  }
}

@MainActor @Test func startingWithoutAccessAsksInASheet() async {
  let model = makeStandInModel(audioInputs: "Capture Card", microphoneAccess: false)
  await show(model) { window in
    await model.start()
    await settle()
    #expect(window.attachedSheet != nil)
  }
}

@MainActor @Test func monitorWithEveryInputWhileRecordingIsDrawn() async {
  let model = makeStandInModel(
    audioInputs: "Capture Card,MacBook Air Microphone",
    videoInputs: "Capture Card,FaceTime HD Camera")
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  await show(model, controls: controls) { _ in
    model.camera.select("FaceTime HD Camera")
    model.microphone.select("MacBook Air Microphone")
    await model.start()
    await settle()
    controls.hide()
    await settle()
    controls.show()
    model.toggleRecording()
    await model.saveScreenshot()
    // Long enough for the note on the saved screenshot to fade.
    await settle(for: .seconds(2))
  }
}

@MainActor @Test func monitorWithoutPictureOrMicrophoneAccessIsDrawn() async {
  let model = makeStandInModel(audioInputs: "Capture Card", microphoneAccess: false)
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  await show(model, controls: controls) { _ in
    await model.checkAccess()
    model.startMonitoring()
    controls.show()
  }
}

@MainActor @Test func leavingMonitorWhileRecordingAsksInASheet() async {
  let model = makeStandInModel(audioInputs: "Capture Card")
  await show(model) { window in
    await model.start()
    model.toggleRecording()
    model.leaveMonitor()
    await settle()
    #expect(window.attachedSheet != nil)
  }
}

@MainActor @Test func recordingsAreDrawn() async {
  await show(makeStandInModel(), page: .recordings) { _ in
    await settle()
  }
}

@MainActor @Test func recordingsWithoutPicturesOrReadableMoviesAreDrawn() async throws {
  let sound = RecordingInfo(
    startedAt: Date(), console: RecordingInfo.Console(start: 0),
    player: RecordingInfo.Player(start: 0))
  let unreadable = RecordingInfo(
    startedAt: Date(timeIntervalSince1970: 0), console: RecordingInfo.Console(start: 0))
  let store = FakeRecordingStore([
    RecordingFolder(
      name: "sound", fileNames: ["console.mov", "player.mov"], info: try sound.jsonData()),
    RecordingFolder(
      name: "unreadable", fileNames: ["console.mov"], info: try unreadable.jsonData()),
  ])
  store.durations = ["Captiv/sound/console.mov": 30, "Captiv/sound/player.mov": 30]
  store.soundOnly = ["Captiv/sound/console.mov", "Captiv/sound/player.mov"]
  let recordings = RecordingLibrary(store: store, playback: SilentRecordingPlayback())
  await show(makeStandInModel(), recordings: recordings, page: .recordings) { _ in
    await settle()
  }
}

@MainActor @Test func deletingARecordingAsksInASheet() async {
  let recordings = RecordingLibrary(store: SampleRecordings(), playback: SilentRecordingPlayback())
  await show(makeStandInModel(), recordings: recordings, page: .recordings) { window in
    if let first = recordings.recordings.first {
      recordings.confirmDeleting(first.id)
    }
    await settle()
    #expect(window.attachedSheet != nil)
  }
}

@MainActor @Test func noRecordingsAreDrawn() async {
  await show(
    makeStandInModel(),
    recordings: RecordingLibrary(store: FakeRecordingStore(), playback: SilentRecordingPlayback()),
    page: .recordings
  ) { _ in }
}

@MainActor @Test func screenshotsAreDrawn() async {
  await show(makeStandInModel(), page: .screenshots) { _ in }
}

@MainActor @Test func deletingAScreenshotAsksInASheet() async {
  let screenshots = ScreenshotLibrary(store: SampleScreenshots())
  await show(makeStandInModel(), screenshots: screenshots, page: .screenshots) { window in
    if let first = screenshots.screenshots.first {
      screenshots.confirmDeleting(first.id)
    }
    await settle()
    #expect(window.attachedSheet != nil)
  }
}

@MainActor @Test func noScreenshotsAreDrawn() async {
  await show(
    makeStandInModel(), screenshots: ScreenshotLibrary(store: FakeScreenshotStore()),
    page: .screenshots
  ) { _ in }
}

@MainActor @Test func viewingScreenshotsIsDrawn() async {
  let screenshots = ScreenshotLibrary(store: SampleScreenshots())
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  await show(
    makeStandInModel(), screenshots: screenshots, controls: controls, page: .screenshots
  ) { window in
    if let first = screenshots.screenshots.first {
      screenshots.view(first.id)
    }
    await settle()
    controls.hide()
    await settle()
    controls.show()
    screenshots.showNext()
    await settle()
    screenshots.confirmDeletingViewed()
    await settle()
    #expect(window.attachedSheet != nil)
  }
}

@MainActor @Test func playingRecordingsIsDrawn() async {
  let recordings = RecordingLibrary(store: SampleRecordings(), playback: SilentRecordingPlayback())
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  await show(makeStandInModel(), recordings: recordings, controls: controls, page: .recordings) {
    _ in
    for recording in recordings.recordings {
      recordings.play(recording.id)
      await settle()
      controls.hide()
      await settle()
      controls.show()
      recordings.player?.togglePlaying()
      await settle(for: .milliseconds(500))
      recordings.closePlayer()
      await settle()
    }
  }
}

@MainActor @Test func playingTheCameraAloneIsDrawn() async throws {
  let info = try RecordingInfo(
    startedAt: Date(),
    player: RecordingInfo.Player(
      start: 0, camera: RecordingInfo.Camera(placement: .standard, mirrored: true))
  ).jsonData()
  let store = FakeRecordingStore([
    RecordingFolder(name: "camera", fileNames: ["player.mov"], info: info)
  ])
  let recordings = RecordingLibrary(store: store, playback: SilentRecordingPlayback())
  await show(makeStandInModel(), recordings: recordings, page: .recordings) { _ in
    recordings.play("camera")
  }
}

@MainActor @Test func windowClosesWhileNotRecording() async {
  await show(makeStandInModel(audioInputs: "Capture Card")) { window in
    #expect(window.delegate?.windowShouldClose?(window) == true)
  }
}
