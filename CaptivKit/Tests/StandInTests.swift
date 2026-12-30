import Foundation
import Testing

@testable import CaptivKit

@Test func staticCaptureInputsListsNamedInputs() {
  let inputs = StaticCaptureInputs(list: "Capture Card,MacBook Air Microphone")
  #expect(
    inputs.inputs() == [
      CaptureInput(id: "Capture Card", name: "Capture Card"),
      CaptureInput(id: "MacBook Air Microphone", name: "MacBook Air Microphone"),
    ]
  )
  #expect(inputs.defaultInputID() == nil)
}

@Test func staticCaptureInputsListsNoInputsFromEmptyList() {
  #expect(StaticCaptureInputs(list: "").inputs().isEmpty)
}

@Test func staticCaptureInputsReportNoChanges() async {
  var changes = StaticCaptureInputs(list: "Capture Card").changes().makeAsyncIterator()
  #expect(await changes.next() == nil)
}

@Test func silentCapturePlaybackAcceptsAnyInputs() {
  SilentCapturePlayback().play(
    audioInputID: "Capture Card",
    audioModeID: "48k-stereo-16",
    videoInputID: "Capture Card",
    videoModeID: "1080p60"
  )
}

@Test func blankPlayerPlaybackAcceptsAnyCameraAndMicrophone() {
  BlankPlayerPlayback().play(
    cameraInputID: "FaceTime HD Camera", cameraModeID: "1080p60",
    microphoneInputID: "MacBook Air Microphone", microphoneModeID: "48k-stereo-16")
  BlankPlayerPlayback().mirrorPreview(true)
}

@Test func blankVideoPreviewMakesAnEmptyView() {
  #expect(BlankVideoPreview().makeView().subviews.isEmpty)
}

@Test func fixedCaptureAccessGivesItsAnswer() async {
  #expect(await FixedCaptureAccess(allowed: true).requestAccess())
  #expect(!(await FixedCaptureAccess(allowed: false).requestAccess()))
  #expect(FixedCaptureAccess(allowed: true).currentAccess() == true)
  #expect(FixedCaptureAccess(allowed: false).currentAccess() == false)
}

@Test func inertRecorderReportsAnEmptyRecordingThatNeverStarts() {
  let recorder = InertRecorder()
  recorder.startRecording(at: "Captiv/2026-12-13-21-04-11-482/console", quality: 0.95)
  #expect(recorder.recordedBytes() == 0)
  #expect(recorder.recordingStart() == nil)
  recorder.stopRecording()
}

@Test func sampleRecordingsListAFewWithPicturesThatCanBeDeleted() async {
  let recordings = SampleRecordings()
  let names = recordings.folders().map(\.name)
  #expect(names.count == 2)
  #expect(recordings.folders().compactMap(Recording.init(folder:)).count == 2)
  #expect(await recordings.duration(ofMovieAt: "console.mov") == 90)
  #expect(await recordings.size(ofFileAt: "console.mov") == 300_000_000)
  #expect(await recordings.hasSound(movieAt: "console.mov"))
  #expect(await recordings.frame(ofMovieAt: "console.mov", at: 1, maxPixelSize: 480) != nil)
  recordings.delete(folder: names[0])
  #expect(recordings.folders().map(\.name) == [names[1]])
}

@Test func sampleScreenshotsListAFewWithPicturesThatCanBeDeleted() async {
  let screenshots = SampleScreenshots()
  let names = screenshots.fileNames()
  #expect(names.count == 3)
  #expect(await screenshots.thumbnail(of: names[0], maxPixelSize: 480) != nil)
  #expect(await screenshots.image(of: names[0]) != nil)
  screenshots.delete(names[0])
  #expect(screenshots.fileNames() == Array(names.dropFirst()))
}

@Test func silentRecordingPlaybackLoadsTheMoviesAskedForAndPlaysNothing() async {
  let playback = SilentRecordingPlayback()
  #expect(
    await playback.load(console: "console.mov", player: nil)
      == LoadedMovies(console: LoadedMovie(duration: 90, aspectRatio: 16 / 9, hasSound: true)))
  #expect(
    await playback.load(console: nil, player: "player.mov")
      == LoadedMovies(player: LoadedMovie(duration: 90, aspectRatio: 4 / 3, hasSound: true)))
  #expect(playback.consolePreview is BlankVideoPreview)
  #expect(playback.playerPreview is BlankVideoPreview)
  playback.mirrorPlayer(true)
  playback.pause(at: MovieTimes(console: 0))
  playback.play(from: MovieTimes(console: 0), at: Date())
  playback.stop()
}

@Test func inertRecordingInfoSaverKeepsNothing() {
  InertRecordingInfoSaver().save(
    RecordingInfo(startedAt: Date()), inFolder: "Captiv/2026-12-13-21-04-11-482")
}

@Test func inertScreenshotSaverReportsSaved() async {
  #expect(await InertScreenshotSaver().saveScreenshot())
}

@Test func inertSettingsStoreKeepsNothing() {
  let store = InertSettingsStore()
  store.save(CaptureSettings(recordingQuality: 40))
  #expect(store.load() == CaptureSettings())
}
