import Testing

@testable import CaptivKit

private func makeModel(
  audioInputs: FakeCaptureInputs = FakeCaptureInputs(list: [microphone], defaultID: "mic"),
  videoInputs: FakeCaptureInputs = FakeCaptureInputs(list: [camera], defaultID: "cam"),
  videoModes: FakeVideoModes = FakeVideoModes(),
  playback: RecordingCapturePlayback = RecordingCapturePlayback(),
  recorder: FakeRecorder = FakeRecorder(),
  screenshots: FakeScreenshotSaver = FakeScreenshotSaver(),
  levels: any AudioLevelSource = FixedAudioLevel(decibels: nil),
  sleepBlocker: RecordingSleepBlocker = RecordingSleepBlocker(),
  microphoneAccess: FakeCaptureAccess = FakeCaptureAccess(allowed: true),
  cameraAccess: FakeCaptureAccess = FakeCaptureAccess(allowed: true)
) -> CaptureModel {
  CaptureModel(
    audioInputs: audioInputs,
    videoInputs: videoInputs,
    videoModes: videoModes,
    playback: playback,
    recorder: recorder,
    screenshots: screenshots,
    preview: BlankVideoPreview(),
    levels: levels,
    sleepBlocker: sleepBlocker,
    microphoneAccess: microphoneAccess,
    cameraAccess: cameraAccess
  )
}

@Test func refreshPlaysDefaultAudioAndVideoInputsTogether() async {
  let playback = RecordingCapturePlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(playback: playback, sleepBlocker: sleepBlocker)
  await model.checkAccess()
  model.refresh()
  #expect(model.audio.selectedID == "mic")
  #expect(model.video.selectedID == "cam")
  #expect(playback.played == [Played(audio: "mic", video: "cam")])
  #expect(sleepBlocker.blocking == [true])
}

@Test func refreshPlaysNothingWithoutInputs() async {
  let playback = RecordingCapturePlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(
    audioInputs: FakeCaptureInputs(list: [], defaultID: nil),
    videoInputs: FakeCaptureInputs(list: [], defaultID: nil),
    playback: playback,
    sleepBlocker: sleepBlocker
  )
  await model.checkAccess()
  model.refresh()
  #expect(playback.played.isEmpty)
  #expect(sleepBlocker.blocking.isEmpty)
}

@Test func selectingAnotherInputPlaysIt() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [camera, card], defaultID: "cam"),
    playback: playback
  )
  await model.checkAccess()
  model.refresh()
  model.video.select("card")
  #expect(
    playback.played == [Played(audio: "mic", video: "cam"), Played(audio: "mic", video: "card")])
}

@Test func selectingPlayingInputAgainDoesNotRestartIt() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback)
  await model.checkAccess()
  model.refresh()
  model.audio.select("mic")
  #expect(playback.played == [Played(audio: "mic", video: "cam")])
}

@Test func playingOnlyVideoKeepsTheMacAwake() async {
  let playback = RecordingCapturePlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(playback: playback, sleepBlocker: sleepBlocker)
  await model.checkAccess()
  model.refresh()
  model.audio.select(nil)
  #expect(playback.played.last == Played(audio: nil, video: "cam"))
  #expect(sleepBlocker.blocking == [true, true])
}

@Test func choosingNoneForBothStopsEverything() async {
  let playback = RecordingCapturePlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(playback: playback, sleepBlocker: sleepBlocker)
  await model.checkAccess()
  model.refresh()
  model.audio.select(nil)
  model.video.select(nil)
  #expect(playback.played.last == Played(audio: nil, video: nil))
  #expect(sleepBlocker.blocking == [true, true, false])
}

@Test func disconnectedInputStopsAndResumesWhenItReconnects() async {
  let audioInputs = FakeCaptureInputs(list: [microphone, card], defaultID: "card")
  let videoInputs = FakeCaptureInputs(list: [camera], defaultID: "cam")
  let playback = RecordingCapturePlayback()
  let model = makeModel(audioInputs: audioInputs, videoInputs: videoInputs, playback: playback)
  await model.checkAccess()
  model.refresh()
  audioInputs.change(to: [microphone], defaultID: "mic")
  videoInputs.finish()
  await model.watchInputs()
  #expect(playback.played.last == Played(audio: nil, video: "cam"))
  audioInputs.change(to: [microphone, card], defaultID: "card")
  videoInputs.finish()
  await model.watchInputs()
  #expect(playback.played.last == Played(audio: "card", video: "cam"))
}

@Test func disconnectedVideoInputResumesInChosenMode() async {
  let audioInputs = FakeCaptureInputs(list: [microphone], defaultID: "mic")
  let videoInputs = FakeCaptureInputs(list: [card], defaultID: "card")
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    audioInputs: audioInputs,
    videoInputs: videoInputs,
    videoModes: FakeVideoModes(modes: ["card": [fast, slow]], active: ["card": "slow"]),
    playback: playback
  )
  await model.checkAccess()
  model.refresh()
  model.selectVideoMode("fast")
  videoInputs.change(to: [], defaultID: nil)
  audioInputs.finish()
  await model.watchInputs()
  #expect(model.canPlayVideo)
  #expect(playback.played.last == Played(audio: "mic", video: nil))
  videoInputs.change(to: [card], defaultID: "card")
  audioInputs.finish()
  await model.watchInputs()
  #expect(model.selectedVideoModeID == "fast")
  #expect(playback.played.last == Played(audio: "mic", video: "card", mode: "fast"))
}
@Test func nothingPlaysBeforeAccessIsChecked() {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback)
  model.refresh()
  #expect(model.hasMicrophoneAccess == nil)
  #expect(model.hasCameraAccess == nil)
  #expect(playback.played.isEmpty)
}

@Test func deniedMicrophoneAccessPlaysOnlyVideo() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback, microphoneAccess: FakeCaptureAccess(allowed: false))
  await model.checkAccess()
  model.refresh()
  #expect(model.hasMicrophoneAccess == false)
  #expect(!model.canPlayAudio)
  #expect(model.canPlayVideo)
  #expect(playback.played == [Played(audio: nil, video: "cam")])
}

@Test func deniedCameraAccessPlaysOnlyAudio() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback, cameraAccess: FakeCaptureAccess(allowed: false))
  await model.checkAccess()
  model.refresh()
  #expect(model.hasCameraAccess == false)
  #expect(model.canPlayAudio)
  #expect(!model.canPlayVideo)
  #expect(playback.played == [Played(audio: "mic", video: nil)])
}

@Test func cannotPlayAKindWithoutInputs() async {
  let model = makeModel(videoInputs: FakeCaptureInputs(list: [], defaultID: nil))
  await model.checkAccess()
  model.refresh()
  #expect(model.canPlayAudio)
  #expect(!model.canPlayVideo)
}

@Test func allowingAccessLaterPlaysSelectedInputs() async {
  let playback = RecordingCapturePlayback()
  let microphoneAccess = FakeCaptureAccess(allowed: false)
  let model = makeModel(playback: playback, microphoneAccess: microphoneAccess)
  await model.checkAccess()
  model.refresh()
  microphoneAccess.allowed = true
  await model.checkAccess()
  #expect(playback.played.last == Played(audio: "mic", video: "cam"))
}

@Test func levelsStartSilent() {
  #expect(makeModel().levels == Array(repeating: 0, count: CaptureModel.levelCount))
}

@Test func sampleLevelScalesDecibelsBetweenSilenceAndFullScale() {
  let model = makeModel(levels: QueuedAudioLevels([0, -25, -50, -80, 3, nil]))
  for _ in 0..<6 {
    model.sampleLevel()
  }
  #expect(model.levels.count == CaptureModel.levelCount)
  #expect(model.levels.suffix(6) == [1, 0.5, 0, 0, 1, 0])
}

@Test func sampleLevelDropsOldestLevel() {
  let model = makeModel(levels: FixedAudioLevel(decibels: 0))
  for _ in 0..<CaptureModel.levelCount {
    model.sampleLevel()
  }
  #expect(model.levels == Array(repeating: 1, count: CaptureModel.levelCount))
}

/// Video modes for the card, starting slow, and for the camera, starting fast.
private let cardAndCameraModes = FakeVideoModes(
  modes: ["card": [fast, slow, small], "cam": [fast]],
  active: ["card": "slow", "cam": "fast"]
)

@Test func refreshListsSelectedVideoInputsModesAndPlaysItsActiveOne() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card, camera], defaultID: "card"),
    videoModes: cardAndCameraModes,
    playback: playback
  )
  await model.checkAccess()
  model.refresh()
  #expect(model.videoModes == [fast, slow, small])
  #expect(model.selectedVideoModeID == "slow")
  #expect(playback.played == [Played(audio: "mic", video: "card", mode: "slow")])
}

@Test func selectingVideoModePlaysIt() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: cardAndCameraModes,
    playback: playback
  )
  await model.checkAccess()
  model.refresh()
  model.selectVideoMode("fast")
  #expect(model.selectedVideoModeID == "fast")
  #expect(playback.played.last == Played(audio: "mic", video: "card", mode: "fast"))
}

@Test func selectingSameVideoInputKeepsChosenMode() async {
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: cardAndCameraModes
  )
  await model.checkAccess()
  model.refresh()
  model.selectVideoMode("small")
  model.video.select("card")
  #expect(model.selectedVideoModeID == "small")
}

@Test func selectingAnotherVideoInputPlaysItsActiveMode() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card, camera], defaultID: "card"),
    videoModes: cardAndCameraModes,
    playback: playback
  )
  await model.checkAccess()
  model.refresh()
  model.selectVideoMode("small")
  model.video.select("cam")
  #expect(model.videoModes == [fast])
  #expect(model.selectedVideoModeID == "fast")
  #expect(playback.played.last == Played(audio: "mic", video: "cam", mode: "fast"))
}

@Test func selectingNoVideoInputClearsModes() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: cardAndCameraModes,
    playback: playback
  )
  await model.checkAccess()
  model.refresh()
  model.video.select(nil)
  #expect(model.videoModes.isEmpty)
  #expect(model.selectedVideoModeID == nil)
  #expect(playback.played.last == Played(audio: "mic", video: nil))
}

@Test func videoModeIsNotPlayedWithoutCameraAccess() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: cardAndCameraModes,
    playback: playback,
    cameraAccess: FakeCaptureAccess(allowed: false)
  )
  await model.checkAccess()
  model.refresh()
  #expect(playback.played == [Played(audio: "mic", video: nil)])
}

@Test func canStillPlayAudioWhileOnlyAudioInputIsDisconnected() async {
  let audioInputs = FakeCaptureInputs(list: [card], defaultID: "card")
  let videoInputs = FakeCaptureInputs(list: [camera], defaultID: "cam")
  let model = makeModel(audioInputs: audioInputs, videoInputs: videoInputs)
  await model.checkAccess()
  model.refresh()
  audioInputs.change(to: [], defaultID: nil)
  videoInputs.finish()
  await model.watchInputs()
  #expect(model.canPlayAudio)
  #expect(model.audio.missingInput == card)
}

@Test func togglingRecordingStartsAndStopsIt() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  await model.checkAccess()
  model.refresh()
  model.toggleRecording()
  #expect(model.isRecording)
  #expect(model.recordingStart != nil)
  model.toggleRecording()
  #expect(!model.isRecording)
  #expect(recorder.calls == ["start", "stop"])
}

@Test func recordingDoesNotStartWhileNothingPlays() {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  model.toggleRecording()
  #expect(!model.isRecording)
  #expect(recorder.calls.isEmpty)
}

@Test func recordingStopsOnceNothingPlays() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  await model.checkAccess()
  model.refresh()
  model.toggleRecording()
  model.audio.select(nil)
  #expect(model.isRecording)
  model.video.select(nil)
  #expect(!model.isRecording)
  #expect(recorder.calls == ["start", "stop"])
}

@Test func samplingRecordingReadsItsSize() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  await model.checkAccess()
  model.refresh()
  model.toggleRecording()
  recorder.bytes = 2048
  model.sampleRecording()
  #expect(model.recordedBytes == 2048)
}

@Test func samplingRecordingNoticesItEndedOnItsOwn() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  await model.checkAccess()
  model.refresh()
  model.toggleRecording()
  recorder.bytes = nil
  model.sampleRecording()
  #expect(!model.isRecording)
  #expect(recorder.calls == ["start"])
}

@Test func samplingRecordingDoesNothingWhileNotRecording() {
  let recorder = FakeRecorder()
  recorder.bytes = 2048
  let model = makeModel(recorder: recorder)
  model.sampleRecording()
  #expect(model.recordedBytes == 0)
}

@Test func savingScreenshotCountsIt() async {
  let screenshots = FakeScreenshotSaver()
  let model = makeModel(screenshots: screenshots)
  await model.checkAccess()
  model.refresh()
  await model.saveScreenshot()
  await model.saveScreenshot()
  #expect(screenshots.saves == 2)
  #expect(model.savedScreenshots == 2)
}

@Test func failedScreenshotIsNotCounted() async {
  let screenshots = FakeScreenshotSaver()
  screenshots.succeeds = false
  let model = makeModel(screenshots: screenshots)
  await model.checkAccess()
  model.refresh()
  await model.saveScreenshot()
  #expect(screenshots.saves == 1)
  #expect(model.savedScreenshots == 0)
}

@Test func screenshotIsNotSavedWhileNoVideoPlays() async {
  let screenshots = FakeScreenshotSaver()
  let model = makeModel(screenshots: screenshots)
  await model.checkAccess()
  model.refresh()
  model.video.select(nil)
  await model.saveScreenshot()
  #expect(screenshots.saves == 0)
  #expect(model.savedScreenshots == 0)
}
