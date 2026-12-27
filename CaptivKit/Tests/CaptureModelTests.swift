import Foundation
import Testing

@testable import CaptivKit

/// Inputs listing the given ones, with the first as the default, that never change, so watching them returns at once.
private func unchangingInputs(_ list: [CaptureInput]) -> FakeCaptureInputs {
  let inputs = FakeCaptureInputs(list: list, defaultID: list.first?.id)
  inputs.finish()
  return inputs
}

private func makeModel(
  audioInputs: FakeCaptureInputs = FakeCaptureInputs(list: [microphone], defaultID: "mic"),
  videoInputs: FakeCaptureInputs = FakeCaptureInputs(list: [camera], defaultID: "cam"),
  cameraInputs: FakeCaptureInputs = unchangingInputs([camera]),
  microphoneInputs: FakeCaptureInputs = unchangingInputs([microphone]),
  audioModes: FakeAudioModes = FakeAudioModes(),
  videoModes: FakeVideoModes = FakeVideoModes(),
  playback: RecordingCapturePlayback = RecordingCapturePlayback(),
  playerPlayback: RecordingPlayerPlayback = RecordingPlayerPlayback(),
  recorder: FakeRecorder = FakeRecorder(),
  playerRecorder: FakeRecorder = FakeRecorder(),
  recordingInfo: MemoryRecordingInfoSaver = MemoryRecordingInfoSaver(),
  screenshots: FakeScreenshotSaver = FakeScreenshotSaver(),
  levels: any AudioLevelSource = FixedAudioLevel(decibels: nil),
  microphoneLevels: any AudioLevelSource = FixedAudioLevel(decibels: nil),
  sleepBlocker: RecordingSleepBlocker = RecordingSleepBlocker(),
  microphoneAccess: FakeCaptureAccess = FakeCaptureAccess(allowed: true),
  cameraAccess: FakeCaptureAccess = FakeCaptureAccess(allowed: true),
  settings: MemorySettingsStore = MemorySettingsStore()
) -> CaptureModel {
  CaptureModel(
    audioInputs: audioInputs,
    videoInputs: videoInputs,
    cameraInputs: cameraInputs,
    microphoneInputs: microphoneInputs,
    audioModes: audioModes,
    videoModes: videoModes,
    playback: playback,
    playerPlayback: playerPlayback,
    recorder: recorder,
    playerRecorder: playerRecorder,
    recordingInfo: recordingInfo,
    screenshots: screenshots,
    preview: BlankVideoPreview(),
    cameraPreview: BlankVideoPreview(),
    levels: levels,
    microphoneLevels: microphoneLevels,
    sleepBlocker: sleepBlocker,
    microphoneAccess: microphoneAccess,
    cameraAccess: cameraAccess,
    settings: settings
  )
}

@Test func refreshPlaysDefaultAudioAndVideoInputsTogether() async {
  let playback = RecordingCapturePlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(playback: playback, sleepBlocker: sleepBlocker)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(playback.played.isEmpty)
  #expect(sleepBlocker.blocking.isEmpty)
}

@Test func selectingAnotherInputPlaysIt() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [camera, card], defaultID: "cam"),
    playback: playback
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.video.select("card")
  #expect(
    playback.played == [Played(audio: "mic", video: "cam"), Played(audio: "mic", video: "card")])
}

@Test func selectingPlayingInputAgainDoesNotRestartIt() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.audio.select("mic")
  #expect(playback.played == [Played(audio: "mic", video: "cam")])
}

@Test func playingOnlyVideoKeepsTheMacAwake() async {
  let playback = RecordingCapturePlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(playback: playback, sleepBlocker: sleepBlocker)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.audio.select(nil)
  #expect(playback.played.last == Played(audio: nil, video: "cam"))
  #expect(sleepBlocker.blocking == [true, true])
}

@Test func choosingNoneForBothStopsEverything() async {
  let playback = RecordingCapturePlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(playback: playback, sleepBlocker: sleepBlocker)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.selectVideoMode("fast")
  videoInputs.change(to: [], defaultID: nil)
  audioInputs.finish()
  await model.watchInputs()
  #expect(model.canPickVideo)
  #expect(playback.played.last == Played(audio: "mic", video: nil))
  videoInputs.change(to: [card], defaultID: "card")
  audioInputs.finish()
  await model.watchInputs()
  #expect(model.selectedVideoModeID == "fast")
  #expect(playback.played.last == Played(audio: "mic", video: "card", mode: "fast"))
}
@Test func nothingPlaysBeforeAccessIsChecked() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    playback: playback,
    microphoneAccess: FakeCaptureAccess(allowed: true, current: nil),
    cameraAccess: FakeCaptureAccess(allowed: true, current: nil))
  model.refresh()
  model.startMonitoring()
  #expect(model.hasMicrophoneAccess == nil)
  #expect(model.hasCameraAccess == nil)
  #expect(playback.played.isEmpty)
}

@Test func nothingPlaysBeforeMonitoringStarts() async {
  let playback = RecordingCapturePlayback()
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    playback: playback, playerPlayback: playerPlayback,
    settings: MemorySettingsStore(CaptureSettings(cameraInput: .input(camera))))
  model.refresh()
  await model.checkAccess()
  #expect(!model.isMonitoring)
  #expect(playback.played.isEmpty)
  #expect(playerPlayback.shown.isEmpty)
}

@Test func accessKnownAtLaunchIsReadWithoutAsking() {
  let microphoneAccess = FakeCaptureAccess(allowed: true, current: false)
  let cameraAccess = FakeCaptureAccess(allowed: true, current: true)
  let model = makeModel(microphoneAccess: microphoneAccess, cameraAccess: cameraAccess)
  #expect(model.hasMicrophoneAccess == false)
  #expect(model.hasCameraAccess == true)
  #expect(microphoneAccess.requests == 0)
  #expect(cameraAccess.requests == 0)
}

@Test func stoppingMonitoringStopsEverythingUntilStartedAgain() async {
  let playback = RecordingCapturePlayback()
  let playerPlayback = RecordingPlayerPlayback()
  let recorder = FakeRecorder()
  let sleepBlocker = RecordingSleepBlocker()
  let model = makeModel(
    playback: playback, playerPlayback: playerPlayback, recorder: recorder,
    sleepBlocker: sleepBlocker,
    settings: MemorySettingsStore(CaptureSettings(cameraInput: .input(camera))))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.toggleRecording()
  await model.saveScreenshot()
  #expect(model.notice != nil)
  model.stopMonitoring()
  #expect(!model.isMonitoring)
  #expect(!model.isRecording)
  #expect(model.notice == nil)
  #expect(recorder.calls == ["start", "stop"])
  #expect(playback.played.last == Played(audio: nil, video: nil))
  #expect(playerPlayback.shown.last?.camera == nil)
  #expect(sleepBlocker.blocking == [true, false])
  model.startMonitoring()
  #expect(model.isMonitoring)
  #expect(playback.played.last == Played(audio: "mic", video: "cam"))
  #expect(playerPlayback.shown.last?.camera == "cam")
}

@Test func deniedMicrophoneAccessPlaysOnlyVideo() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback, microphoneAccess: FakeCaptureAccess(allowed: false))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.hasMicrophoneAccess == false)
  #expect(model.canPickAudio)
  #expect(model.audioLacksAccess)
  #expect(model.canPickVideo)
  #expect(!model.videoLacksAccess)
  #expect(playback.played == [Played(audio: nil, video: "cam")])
  #expect(model.videoStatus == nil)
  model.audio.select(nil)
  #expect(!model.audioLacksAccess)
}

@Test func deniedCameraAccessPlaysOnlyAudio() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback, cameraAccess: FakeCaptureAccess(allowed: false))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.hasCameraAccess == false)
  #expect(model.canPickAudio)
  #expect(!model.audioLacksAccess)
  #expect(model.canPickVideo)
  #expect(model.videoLacksAccess)
  #expect(
    model.videoStatus
      == CaptureModel.VideoStatus(text: "No camera access", systemImage: "video.slash.fill"))
  #expect(playback.played == [Played(audio: "mic", video: nil)])
  model.video.select(nil)
  #expect(!model.videoLacksAccess)
  #expect(
    model.videoStatus
      == CaptureModel.VideoStatus(text: "No video input", systemImage: "video.slash.fill"))
}

@Test func cannotPlayAKindWithoutInputs() async {
  let model = makeModel(videoInputs: FakeCaptureInputs(list: [], defaultID: nil))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.canPickAudio)
  #expect(!model.canPickVideo)
}

@Test func allowingAccessLaterPlaysSelectedInputs() async {
  let playback = RecordingCapturePlayback()
  let microphoneAccess = FakeCaptureAccess(allowed: false)
  let model = makeModel(playback: playback, microphoneAccess: microphoneAccess)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  microphoneAccess.allowed = true
  await model.checkAccess()
  #expect(playback.played.last == Played(audio: "mic", video: "cam"))
}

@Test func startingWithAccessAllowedStartsMonitoring() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(playback: playback)
  model.refresh()
  await model.start()
  #expect(model.isMonitoring)
  #expect(!model.isConfirmingStart)
  #expect(playback.played == [Played(audio: "mic", video: "cam")])
}

@Test func startingWithoutMicrophoneAccessAsksFirst() async {
  let model = makeModel(microphoneAccess: FakeCaptureAccess(allowed: false))
  model.refresh()
  await model.start()
  #expect(!model.isMonitoring)
  #expect(model.isConfirmingStart)
  #expect(!model.lacksCameraAccess)
  #expect(model.lacksMicrophoneAccess)
  #expect(model.missingAccessTitle == "No microphone access")
  #expect(
    model.accessSettingsURL.absoluteString
      == "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
}

@Test func startingWithoutCameraOrMicrophoneAccessAsksFirstForCamera() async {
  let model = makeModel(
    microphoneAccess: FakeCaptureAccess(allowed: false),
    cameraAccess: FakeCaptureAccess(allowed: false))
  model.refresh()
  await model.start()
  #expect(model.isConfirmingStart)
  #expect(model.missingAccessTitle == "No camera or microphone access")
  #expect(
    model.accessSettingsURL.absoluteString
      == "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")
}

@Test func selectedCameraOrMicrophoneLacksAccessLikeTheInputs() async {
  let model = makeModel(
    audioInputs: FakeCaptureInputs(list: [], defaultID: nil),
    videoInputs: FakeCaptureInputs(list: [], defaultID: nil),
    microphoneAccess: FakeCaptureAccess(allowed: false),
    cameraAccess: FakeCaptureAccess(allowed: false))
  model.refresh()
  await model.checkAccess()
  #expect(!model.lacksCameraAccess)
  #expect(!model.lacksMicrophoneAccess)
  model.camera.select("cam")
  model.microphone.select("mic")
  await model.checkAccess()
  #expect(model.lacksCameraAccess)
  #expect(model.lacksMicrophoneAccess)
}

@Test func leavingMonitorStopsMonitoring() async {
  let model = makeModel()
  model.refresh()
  await model.start()
  model.leaveMonitor()
  #expect(!model.isMonitoring)
  #expect(!model.isConfirmingLeave)
}

@Test func leavingMonitorWhileRecordingAsksFirst() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  model.refresh()
  await model.start()
  model.toggleRecording()
  model.leaveMonitor()
  #expect(model.isMonitoring)
  #expect(model.isRecording)
  #expect(model.isConfirmingLeave)
  #expect(recorder.calls == ["start"])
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

@Test func sampleMicrophoneLevelTracksMicrophoneApartFromAudio() {
  let model = makeModel(
    levels: FixedAudioLevel(decibels: 0), microphoneLevels: FixedAudioLevel(decibels: -25))
  model.sampleMicrophoneLevel()
  #expect(model.microphoneLevels.count == CaptureModel.levelCount)
  #expect(model.microphoneLevels.last == 0.5)
  #expect(model.levels.last == 0)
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.selectVideoMode("fast")
  #expect(model.selectedVideoModeID == "fast")
  #expect(playback.played.last == Played(audio: "mic", video: "card", mode: "fast"))
}

@Test func selectingSameVideoInputKeepsChosenMode() async {
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: cardAndCameraModes
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(playback.played == [Played(audio: "mic", video: nil)])
}

@Test func canStillPlayAudioWhileOnlyAudioInputIsDisconnected() async {
  let audioInputs = FakeCaptureInputs(list: [card], defaultID: "card")
  let videoInputs = FakeCaptureInputs(list: [camera], defaultID: "cam")
  let model = makeModel(audioInputs: audioInputs, videoInputs: videoInputs)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  audioInputs.change(to: [], defaultID: nil)
  videoInputs.finish()
  await model.watchInputs()
  #expect(model.canPickAudio)
  #expect(model.audio.missingInput == card)
}

@Test func togglingRecordingStartsAndStopsIt() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.toggleRecording()
  recorder.bytes = 2048
  model.sampleRecording()
  #expect(model.recordedBytes == 2048)
}

@Test func samplingRecordingNoticesItEndedOnItsOwn() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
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

@Test func savingScreenshotNotesIt() async {
  let screenshots = FakeScreenshotSaver()
  let model = makeModel(screenshots: screenshots)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  await model.saveScreenshot()
  await model.saveScreenshot()
  #expect(screenshots.saves == 2)
  #expect(model.notice == .screenshotSaved)
  #expect(model.noticeCount == 2)
}

@Test func failedScreenshotIsNotNoted() async {
  let screenshots = FakeScreenshotSaver()
  screenshots.succeeds = false
  let model = makeModel(screenshots: screenshots)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  await model.saveScreenshot()
  #expect(screenshots.saves == 1)
  #expect(model.notice == nil)
  #expect(model.noticeCount == 0)
}

@Test func screenshotIsNotSavedWhileNoVideoPlays() async {
  let screenshots = FakeScreenshotSaver()
  let model = makeModel(screenshots: screenshots)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.video.select(nil)
  await model.saveScreenshot()
  #expect(screenshots.saves == 0)
  #expect(model.notice == .nothingToScreenshot(lacksAccess: false))
  #expect(model.noticeCount == 1)
}

@Test func screenshotWithoutCameraAccessIsNotedForLackingIt() async {
  let screenshots = FakeScreenshotSaver()
  let model = makeModel(screenshots: screenshots, cameraAccess: FakeCaptureAccess(allowed: false))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  await model.saveScreenshot()
  #expect(screenshots.saves == 0)
  #expect(model.notice == .nothingToScreenshot(lacksAccess: true))
}

@Test func recordingWithNothingPlayingIsNoted() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.audio.select(nil)
  model.video.select(nil)
  model.toggleRecording()
  #expect(!model.isRecording)
  #expect(recorder.calls.isEmpty)
  #expect(model.notice == .nothingToRecord(lacksAccess: false))
  model.toggleRecording()
  #expect(model.noticeCount == 2)
}

@Test func recordingWithoutAccessIsNotedForLackingItForAnySelectedKind() async {
  let deniedMicrophone = makeModel(
    videoInputs: FakeCaptureInputs(list: [], defaultID: nil),
    microphoneAccess: FakeCaptureAccess(allowed: false))
  deniedMicrophone.refresh()
  await deniedMicrophone.checkAccess()
  deniedMicrophone.startMonitoring()
  deniedMicrophone.toggleRecording()
  #expect(deniedMicrophone.notice == .nothingToRecord(lacksAccess: true))
  let deniedCamera = makeModel(
    audioInputs: FakeCaptureInputs(list: [], defaultID: nil),
    cameraAccess: FakeCaptureAccess(allowed: false))
  deniedCamera.refresh()
  await deniedCamera.checkAccess()
  deniedCamera.startMonitoring()
  deniedCamera.toggleRecording()
  #expect(deniedCamera.notice == .nothingToRecord(lacksAccess: true))
  let deniedPlayer = makeModel(
    audioInputs: FakeCaptureInputs(list: [], defaultID: nil),
    videoInputs: FakeCaptureInputs(list: [], defaultID: nil),
    microphoneAccess: FakeCaptureAccess(allowed: false),
    cameraAccess: FakeCaptureAccess(allowed: false))
  deniedPlayer.refresh()
  deniedPlayer.camera.select("cam")
  deniedPlayer.microphone.select("mic")
  await deniedPlayer.checkAccess()
  deniedPlayer.toggleRecording()
  #expect(deniedPlayer.notice == .nothingToRecord(lacksAccess: true))
  deniedPlayer.camera.select(nil)
  deniedPlayer.toggleRecording()
  #expect(deniedPlayer.notice == .nothingToRecord(lacksAccess: true))
  #expect(deniedPlayer.noticeCount == 2)
}

@Test func noticesSayWhatHappened() {
  #expect(CaptureModel.Notice.screenshotSaved.text == "Screenshot saved")
  #expect(CaptureModel.Notice.nothingToRecord(lacksAccess: false).text == "Nothing to record")
  #expect(
    CaptureModel.Notice.nothingToRecord(lacksAccess: true).text
      == "Nothing to record without camera or microphone access")
  #expect(
    CaptureModel.Notice.nothingToScreenshot(lacksAccess: false).text == "Nothing to screenshot")
  #expect(
    CaptureModel.Notice.nothingToScreenshot(lacksAccess: true).text
      == "Nothing to screenshot without camera access")
}

/// Audio modes for the microphone, starting in stereo, and for the card, starting in mono.
private let microphoneAndCardAudioModes = FakeAudioModes(
  modes: ["mic": [stereo, mono], "card": [mono]],
  active: ["mic": "stereo", "card": "mono"]
)

@Test func refreshListsSelectedAudioInputsModesAndPlaysItsActiveOne() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(audioModes: microphoneAndCardAudioModes, playback: playback)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.audioModes == [stereo, mono])
  #expect(model.selectedAudioModeID == "stereo")
  #expect(playback.played == [Played(audio: "mic", video: "cam", audioMode: "stereo")])
}

@Test func selectingAudioModePlaysIt() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(audioModes: microphoneAndCardAudioModes, playback: playback)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.selectAudioMode("mono")
  #expect(playback.played.last == Played(audio: "mic", video: "cam", audioMode: "mono"))
}

@Test func selectingAnotherAudioInputPlaysItsActiveMode() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    audioInputs: FakeCaptureInputs(list: [microphone, card], defaultID: "mic"),
    audioModes: microphoneAndCardAudioModes,
    playback: playback
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.audio.select("card")
  #expect(model.audioModes == [mono])
  #expect(playback.played.last == Played(audio: "card", video: "cam", audioMode: "mono"))
  model.audio.select("card")
  #expect(model.audioModes == [mono])
}

@Test func selectingNoAudioInputClearsModes() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(audioModes: microphoneAndCardAudioModes, playback: playback)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.audio.select(nil)
  #expect(model.audioModes.isEmpty)
  #expect(model.selectedAudioModeID == nil)
  #expect(playback.played.last == Played(audio: nil, video: "cam"))
}

private let yuv1080p60 = VideoMode(
  id: "yuv1080p60", encoding: "YUV", width: 1920, height: 1080, frameRate: 60)
private let yuv1080p30 = VideoMode(
  id: "yuv1080p30", encoding: "YUV", width: 1920, height: 1080, frameRate: 30)
private let yuv720p60 = VideoMode(
  id: "yuv720p60", encoding: "YUV", width: 1280, height: 720, frameRate: 60)
private let mjpeg1080p30 = VideoMode(
  id: "mjpeg1080p30", encoding: "MJPEG", width: 1920, height: 1080, frameRate: 30)
private let mjpeg720p60 = VideoMode(
  id: "mjpeg720p60", encoding: "MJPEG", width: 1280, height: 720, frameRate: 60)
private let mjpeg720p50 = VideoMode(
  id: "mjpeg720p50", encoding: "MJPEG", width: 1280, height: 720, frameRate: 50)
private let h264720p30 = VideoMode(
  id: "h264720p30", encoding: "H.264", width: 1280, height: 720, frameRate: 30)

/// A model whose camera offers modes in three encodings, playing the given one.
private func makeModelWithEncodings(active: String) async -> CaptureModel {
  let model = makeModel(
    videoModes: FakeVideoModes(
      modes: [
        "cam": [
          yuv720p60, yuv1080p30, yuv1080p60, mjpeg720p50, mjpeg1080p30, mjpeg720p60, h264720p30,
        ]
      ],
      active: ["cam": active]
    )
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  return model
}

@Test func videoModePartsListWhatTheChoicesBeforeThemOffer() async {
  let model = await makeModelWithEncodings(active: "yuv1080p60")
  #expect(model.selectedVideoMode == yuv1080p60)
  #expect(model.videoEncodings == ["YUV", "MJPEG", "H.264"])
  #expect(
    model.videoResolutions == [
      VideoResolution(width: 1920, height: 1080), VideoResolution(width: 1280, height: 720),
    ])
  #expect(model.videoFrameRates == [60, 30])
}

@Test func selectingEncodingKeepsResolutionAndNearestFrameRate() async {
  let model = await makeModelWithEncodings(active: "yuv1080p60")
  model.selectVideoEncoding("MJPEG")
  #expect(model.selectedVideoModeID == "mjpeg1080p30")
}

@Test func selectingEncodingWithoutResolutionTakesItsLargest() async {
  let model = await makeModelWithEncodings(active: "yuv1080p60")
  model.selectVideoEncoding("H.264")
  #expect(model.selectedVideoModeID == "h264720p30")
}

@Test func selectingResolutionTakesNearestFrameRate() async {
  let model = await makeModelWithEncodings(active: "mjpeg1080p30")
  model.selectVideoFrameRate(30)
  model.selectVideoResolution(VideoResolution(width: 1280, height: 720))
  #expect(model.selectedVideoModeID == "mjpeg720p50")
  model.selectVideoFrameRate(60)
  #expect(model.selectedVideoModeID == "mjpeg720p60")
}

@Test func selectingFrameRateKeepsEncodingAndResolution() async {
  let model = await makeModelWithEncodings(active: "yuv1080p60")
  model.selectVideoFrameRate(30)
  #expect(model.selectedVideoModeID == "yuv1080p30")
}

@Test func videoModePartsNeedASelectedMode() async {
  let model = makeModel()
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.selectedVideoMode == nil)
  #expect(model.videoResolutions.isEmpty)
  #expect(model.videoFrameRates.isEmpty)
  model.selectVideoEncoding("YUV")
  model.selectVideoResolution(VideoResolution(width: 1920, height: 1080))
  model.selectVideoFrameRate(60)
  #expect(model.selectedVideoModeID == nil)
}

@Test func recordingStartsAtSelectedQuality() async {
  let recorder = FakeRecorder()
  let model = makeModel(recorder: recorder)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.recordingQuality == 95)
  model.selectRecordingQuality(40)
  model.toggleRecording()
  #expect(recorder.qualities == [0.4])
}

@Test func recordingQualityStaysBetweenZeroAndHundred() {
  let model = makeModel()
  model.selectRecordingQuality(140)
  #expect(model.recordingQuality == 100)
  model.selectRecordingQuality(-5)
  #expect(model.recordingQuality == 0)
}

@Test func recordingQualitySliderValueRoundsToWholeQuality() {
  let model = makeModel()
  #expect(model.recordingQualitySliderValue == 95)
  model.recordingQualitySliderValue = 49.6
  #expect(model.recordingQuality == 50)
  model.recordingQualitySliderValue = 120
  #expect(model.recordingQuality == 100)
}

private let rate48Stereo16 = AudioMode(
  id: "48-stereo-16", sampleRate: 48000, channelCount: 2, bitDepth: 16)
private let rate48Stereo24 = AudioMode(
  id: "48-stereo-24", sampleRate: 48000, channelCount: 2, bitDepth: 24)
private let rate48Mono16 = AudioMode(
  id: "48-mono-16", sampleRate: 48000, channelCount: 1, bitDepth: 16)
private let rate96Mono32 = AudioMode(
  id: "96-mono-32", sampleRate: 96000, channelCount: 1, bitDepth: 32)

/// A model whose microphone offers modes at two sample rates, playing the given one.
private func makeModelWithAudioModes(active: String) async -> CaptureModel {
  let model = makeModel(
    audioModes: FakeAudioModes(
      modes: ["mic": [rate48Mono16, rate48Stereo16, rate96Mono32, rate48Stereo24]],
      active: ["mic": active]
    )
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  return model
}

@Test func audioModePartsListWhatTheChoicesBeforeThemOffer() async {
  let model = await makeModelWithAudioModes(active: "48-stereo-16")
  #expect(model.selectedAudioMode == rate48Stereo16)
  #expect(model.audioSampleRates == [96000, 48000])
  #expect(model.audioChannelCounts == [2, 1])
  #expect(model.audioBitDepths == [24, 16])
}

@Test func selectingSampleRateKeepsNearestChannelsAndBitDepth() async {
  let model = await makeModelWithAudioModes(active: "48-stereo-24")
  model.selectAudioSampleRate(96000)
  #expect(model.selectedAudioModeID == "96-mono-32")
  model.selectAudioSampleRate(48000)
  #expect(model.selectedAudioModeID == "48-mono-16")
}

@Test func selectingChannelsKeepsNearestBitDepth() async {
  let model = await makeModelWithAudioModes(active: "48-mono-16")
  model.selectAudioChannelCount(2)
  #expect(model.selectedAudioModeID == "48-stereo-16")
}

@Test func selectingBitDepthKeepsSampleRateAndChannels() async {
  let model = await makeModelWithAudioModes(active: "48-stereo-16")
  model.selectAudioBitDepth(24)
  #expect(model.selectedAudioModeID == "48-stereo-24")
}

@Test func audioModePartsNeedASelectedMode() async {
  let model = makeModel()
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.selectedAudioMode == nil)
  #expect(model.audioChannelCounts.isEmpty)
  #expect(model.audioBitDepths.isEmpty)
  model.selectAudioSampleRate(48000)
  model.selectAudioChannelCount(2)
  model.selectAudioBitDepth(16)
  #expect(model.selectedAudioModeID == nil)
}

@Test func choosingInputsModesAndQualitySavesThem() async {
  let settings = MemorySettingsStore()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [camera, card], defaultID: "cam"),
    audioModes: microphoneAndCardAudioModes,
    videoModes: cardAndCameraModes,
    settings: settings
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.selectAudioMode("mono")
  model.video.select("card")
  model.selectVideoMode("fast")
  model.selectRecordingQuality(40)
  #expect(
    settings.saved
      == CaptureSettings(
        audioInput: nil,
        videoInput: .input(card),
        cameraInput: .noInput,
        cameraPlacement: .standard,
        mirrorsCamera: true,
        microphoneInput: .noInput,
        audioModes: ["mic": AudioModeSetting(mono)],
        videoModes: ["card": VideoModeSetting(fast)],
        recordingQuality: 40
      )
  )
  model.audio.select(nil)
  #expect(settings.saved.audioInput == .noInput)
}

@Test func refreshRestoresSavedInputsModesAndQuality() async {
  let playback = RecordingCapturePlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [camera, card], defaultID: "cam"),
    audioModes: microphoneAndCardAudioModes,
    videoModes: cardAndCameraModes,
    playback: playback,
    settings: MemorySettingsStore(
      CaptureSettings(
        audioInput: .noInput,
        videoInput: .input(card),
        videoModes: ["card": VideoModeSetting(fast)],
        recordingQuality: 40
      )
    )
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.audio.selectedID == nil)
  #expect(model.video.selectedID == "card")
  #expect(model.selectedVideoModeID == "fast")
  #expect(model.recordingQuality == 40)
  #expect(playback.played.last == Played(audio: nil, video: "card", mode: "fast"))
}

@Test func refreshRestoresSavedAudioMode() async {
  let model = makeModel(
    audioModes: microphoneAndCardAudioModes,
    settings: MemorySettingsStore(CaptureSettings(audioModes: ["mic": AudioModeSetting(mono)]))
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.selectedAudioModeID == "mono")
}

@Test func savedRecordingQualityStaysBetweenZeroAndHundred() {
  let model = makeModel(settings: MemorySettingsStore(CaptureSettings(recordingQuality: 140)))
  #expect(model.recordingQuality == 100)
}

@Test func savedVideoModeFallsBackToClosestOrActiveMode() async {
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card, camera], defaultID: "card"),
    videoModes: cardAndCameraModes,
    settings: MemorySettingsStore(
      CaptureSettings(
        videoModes: [
          "card": VideoModeSetting(encoding: "YUV 4:2:0", width: 1920, height: 1080, frameRate: 50),
          "cam": VideoModeSetting(encoding: "H.264", width: 1920, height: 1080, frameRate: 60),
        ]
      )
    )
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.selectedVideoModeID == "fast")
  model.video.select("cam")
  #expect(model.selectedVideoModeID == "fast")
}

@Test func switchingBackToInputRestoresModeChosenForIt() async {
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card, camera], defaultID: "card"),
    videoModes: cardAndCameraModes
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.selectVideoMode("small")
  model.video.select("cam")
  model.video.select("card")
  #expect(model.selectedVideoModeID == "small")
}

@Test func savedInputMissingAtLaunchPlaysInSavedModeOnceConnected() async {
  let playback = RecordingCapturePlayback()
  let audioInputs = FakeCaptureInputs(list: [microphone], defaultID: "mic")
  let videoInputs = FakeCaptureInputs(list: [camera], defaultID: "cam")
  let videoModes = FakeVideoModes(modes: ["cam": [fast]], active: ["cam": "fast"])
  let model = makeModel(
    audioInputs: audioInputs,
    videoInputs: videoInputs,
    videoModes: videoModes,
    playback: playback,
    settings: MemorySettingsStore(
      CaptureSettings(videoInput: .input(card), videoModes: ["card": VideoModeSetting(small)])
    )
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.video.missingInput == card)
  #expect(
    model.videoStatus
      == CaptureModel.VideoStatus(
        text: "Capture Card is disconnected", systemImage: "cable.connector.slash"))
  #expect(model.videoModes.isEmpty)
  #expect(playback.played.last == Played(audio: "mic", video: nil))
  videoModes.modes["card"] = [fast, slow, small]
  videoModes.active["card"] = "slow"
  videoInputs.change(to: [camera, card], defaultID: "cam")
  audioInputs.finish()
  await model.watchInputs()
  #expect(model.selectedVideoModeID == "small")
  #expect(playback.played.last == Played(audio: "mic", video: "card", mode: "small"))
}

@Test func refreshShowsNoCameraUntilOneIsChosen() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(playerPlayback: playerPlayback)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.camera.selectedID == nil)
  #expect(model.canPickCamera)
  #expect(!model.isShowingCamera)
  #expect(playerPlayback.shown.isEmpty)
}

@Test func selectingCameraShowsItInItsModeApartFromInputs() async {
  let playback = RecordingCapturePlayback()
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: FakeVideoModes(modes: ["cam": [fast, vga]], active: ["cam": "vga"]),
    playback: playback,
    playerPlayback: playerPlayback
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  #expect(model.isShowingCamera)
  #expect(model.cameraAspectRatio == 4.0 / 3.0)
  #expect(playerPlayback.shown == [Shown(camera: "cam", mode: "vga")])
  #expect(playback.played == [Played(audio: "mic", video: "card")])
  model.camera.select("cam")
  #expect(playerPlayback.shown.count == 1)
  model.camera.select(nil)
  #expect(!model.isShowingCamera)
  #expect(playerPlayback.shown.last == Shown(camera: nil))
  #expect(playback.played.count == 1)
}

@Test func cameraWithoutKnownModeTakesWidescreenShape() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(playerPlayback: playerPlayback)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  #expect(model.cameraAspectRatio == 16.0 / 9.0)
  #expect(playerPlayback.shown == [Shown(camera: "cam")])
}

@Test func cameraIsNotShownWithoutCameraAccess() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    playerPlayback: playerPlayback,
    cameraAccess: FakeCaptureAccess(allowed: false),
    settings: MemorySettingsStore(CaptureSettings(cameraInput: .input(camera)))
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.canPickCamera)
  #expect(model.cameraLacksAccess)
  #expect(!model.isShowingCamera)
  #expect(playerPlayback.shown.isEmpty)
  model.camera.select(nil)
  #expect(!model.cameraLacksAccess)
}

@Test func cannotShowCameraWithoutCameras() async {
  let model = makeModel(cameraInputs: unchangingInputs([]))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(!model.canPickCamera)
}

@Test func checkingAccessAsksOnlyForWhatTheSelectedInputsNeed() async {
  let microphoneAccess = FakeCaptureAccess(allowed: true, current: nil)
  let cameraAccess = FakeCaptureAccess(allowed: true, current: nil)
  let model = makeModel(
    audioInputs: FakeCaptureInputs(list: [], defaultID: nil),
    microphoneAccess: microphoneAccess, cameraAccess: cameraAccess)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(microphoneAccess.requests == 0)
  #expect(model.hasMicrophoneAccess == nil)
  #expect(cameraAccess.requests == 1)
  #expect(model.hasCameraAccess == true)
}

@Test func checkingAccessWithNothingSelectedAsksForNone() async {
  let microphoneAccess = FakeCaptureAccess(allowed: true, current: nil)
  let cameraAccess = FakeCaptureAccess(allowed: true, current: nil)
  let model = makeModel(
    audioInputs: FakeCaptureInputs(list: [], defaultID: nil),
    videoInputs: FakeCaptureInputs(list: [], defaultID: nil),
    microphoneAccess: microphoneAccess, cameraAccess: cameraAccess)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(microphoneAccess.requests == 0)
  #expect(cameraAccess.requests == 0)
}

@Test func selectingAsksForAccessNeverAskedForThenPlays() async {
  let playback = RecordingCapturePlayback()
  let playerPlayback = RecordingPlayerPlayback()
  let microphoneAccess = FakeCaptureAccess(allowed: true, current: nil)
  let cameraAccess = FakeCaptureAccess(allowed: true, current: nil)
  let model = makeModel(
    playback: playback, playerPlayback: playerPlayback,
    microphoneAccess: microphoneAccess, cameraAccess: cameraAccess,
    settings: MemorySettingsStore(CaptureSettings(audioInput: .noInput, videoInput: .noInput)))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.video.select("cam")
  while model.hasCameraAccess == nil {
    await Task.yield()
  }
  #expect(cameraAccess.requests == 1)
  #expect(playback.played.last == Played(audio: nil, video: "cam"))
  model.microphone.select("mic")
  while model.hasMicrophoneAccess == nil {
    await Task.yield()
  }
  #expect(microphoneAccess.requests == 1)
  #expect(playerPlayback.shown.last?.microphone == "mic")
  // Access already asked for isn't asked again, nor anything while not monitoring.
  model.camera.select("cam")
  model.stopMonitoring()
  model.audio.select("mic")
  #expect(cameraAccess.requests == 1)
  #expect(microphoneAccess.requests == 1)
}

@Test func allowingAccessLaterShowsSavedCamera() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    playerPlayback: playerPlayback,
    cameraAccess: FakeCaptureAccess(allowed: true, current: nil),
    settings: MemorySettingsStore(CaptureSettings(cameraInput: .input(camera)))
  )
  model.refresh()
  model.startMonitoring()
  #expect(model.camera.selectedID == "cam")
  #expect(playerPlayback.shown.isEmpty)
  await model.checkAccess()
  #expect(playerPlayback.shown == [Shown(camera: "cam")])
}

@Test func choosingCameraSavesIt() async {
  let settings = MemorySettingsStore()
  let model = makeModel(settings: settings)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  #expect(settings.saved.cameraInput == .input(camera))
  model.camera.select(nil)
  #expect(settings.saved.cameraInput == .noInput)
}

@Test func disconnectedCameraShowsAgainInItsModeOnceReconnected() async {
  let audioInputs = FakeCaptureInputs(list: [microphone], defaultID: "mic")
  let videoInputs = FakeCaptureInputs(list: [card], defaultID: "card")
  let cameraInputs = FakeCaptureInputs(list: [], defaultID: nil)
  let videoModes = FakeVideoModes()
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    audioInputs: audioInputs,
    videoInputs: videoInputs,
    cameraInputs: cameraInputs,
    videoModes: videoModes,
    playerPlayback: playerPlayback,
    settings: MemorySettingsStore(CaptureSettings(cameraInput: .input(camera)))
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.camera.missingInput == camera)
  #expect(model.canPickCamera)
  #expect(!model.isShowingCamera)
  #expect(playerPlayback.shown.isEmpty)
  videoModes.modes["cam"] = [vga]
  videoModes.active["cam"] = "vga"
  cameraInputs.change(to: [camera], defaultID: "cam")
  audioInputs.finish()
  videoInputs.finish()
  await model.watchInputs()
  #expect(model.isShowingCamera)
  #expect(model.cameraAspectRatio == 4.0 / 3.0)
  #expect(playerPlayback.shown == [Shown(camera: "cam", mode: "vga")])
}

@Test func videoAspectRatioIsPlayingModesShape() async {
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [camera, card], defaultID: "cam"),
    videoModes: FakeVideoModes(modes: ["cam": [vga]], active: ["cam": "vga"])
  )
  #expect(model.videoAspectRatio == nil)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.videoAspectRatio == 4.0 / 3.0)
  model.video.select("card")
  #expect(model.videoAspectRatio == nil)
  model.video.select(nil)
  #expect(model.videoAspectRatio == nil)
}

@Test func placingCameraSavesItForNextSession() {
  let settings = MemorySettingsStore()
  let model = makeModel(settings: settings)
  #expect(model.cameraPlacement == .standard)
  let placement = CameraPlacement(x: 0, y: 0.5, width: 0.4)
  model.placeCamera(placement)
  #expect(model.cameraPlacement == placement)
  #expect(settings.saved.cameraPlacement == placement)
  #expect(makeModel(settings: settings).cameraPlacement == placement)
}

/// A model whose camera, selected and showing, offers three modes, starting in the given one.
private func makeModelWithCameraModes(
  active: String = "slow",
  playerPlayback: RecordingPlayerPlayback = RecordingPlayerPlayback(),
  settings: MemorySettingsStore = MemorySettingsStore()
) async -> CaptureModel {
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: FakeVideoModes(modes: ["cam": [fast, slow, small]], active: ["cam": active]),
    playerPlayback: playerPlayback,
    settings: settings
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  return model
}

@Test func selectingCameraListsItsModesAndShowsItsActiveOne() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = await makeModelWithCameraModes(playerPlayback: playerPlayback)
  #expect(model.cameraModes == [fast, slow, small])
  #expect(model.selectedCameraMode == slow)
  #expect(playerPlayback.shown == [Shown(camera: "cam", mode: "slow")])
}

@Test func selectingCameraModeShowsItAndSavesItApartFromVideoModes() async {
  let playerPlayback = RecordingPlayerPlayback()
  let settings = MemorySettingsStore()
  let model = await makeModelWithCameraModes(playerPlayback: playerPlayback, settings: settings)
  model.selectCameraMode("small")
  #expect(model.cameraAspectRatio == 16.0 / 9.0)
  #expect(playerPlayback.shown.last == Shown(camera: "cam", mode: "small"))
  #expect(settings.saved.cameraModes == ["cam": VideoModeSetting(small)])
  #expect(settings.saved.videoModes.isEmpty)
}

@Test func cameraModePartsListWhatTheChoicesBeforeThemOffer() async {
  let model = await makeModelWithCameraModes()
  #expect(model.cameraEncodings == ["YUV 4:2:0", "MJPEG"])
  #expect(model.cameraResolutions == [VideoResolution(width: 1920, height: 1080)])
  #expect(model.cameraFrameRates == [60, 15])
}

@Test func selectingCameraModePartsKeepsTheOthersAsNearAsOffered() async {
  let model = await makeModelWithCameraModes()
  model.selectCameraEncoding("MJPEG")
  #expect(model.selectedCameraModeID == "small")
  model.selectCameraEncoding("YUV 4:2:0")
  #expect(model.selectedCameraModeID == "fast")
  model.selectCameraFrameRate(15)
  #expect(model.selectedCameraModeID == "slow")
  model.selectCameraResolution(VideoResolution(width: 1920, height: 1080))
  #expect(model.selectedCameraModeID == "slow")
}

@Test func cameraModePartsNeedASelectedMode() async {
  let model = makeModel()
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.cameraEncodings.isEmpty)
  #expect(model.cameraResolutions.isEmpty)
  #expect(model.cameraFrameRates.isEmpty)
  model.selectCameraEncoding("MJPEG")
  model.selectCameraResolution(VideoResolution(width: 1280, height: 720))
  model.selectCameraFrameRate(60)
  #expect(model.selectedCameraModeID == nil)
}

@Test func selectingSameCameraKeepsChosenModeAndNoneClearsModes() async {
  let model = await makeModelWithCameraModes()
  model.selectCameraMode("fast")
  model.camera.select("cam")
  #expect(model.selectedCameraModeID == "fast")
  model.camera.select(nil)
  #expect(model.cameraModes.isEmpty)
  #expect(model.selectedCameraModeID == nil)
}

@Test func refreshRestoresSavedCameraModeOrItsClosest() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    videoInputs: FakeCaptureInputs(list: [card], defaultID: "card"),
    videoModes: FakeVideoModes(modes: ["cam": [fast, slow, small]], active: ["cam": "slow"]),
    playerPlayback: playerPlayback,
    settings: MemorySettingsStore(
      CaptureSettings(
        cameraInput: .input(camera),
        cameraModes: [
          "cam": VideoModeSetting(encoding: "MJPEG", width: 1920, height: 1080, frameRate: 30)
        ]
      )
    )
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.selectedCameraModeID == "small")
  #expect(playerPlayback.shown == [Shown(camera: "cam", mode: "small")])
}

@Test func recordingRecordsConsoleAndPlayerIntoOneFolderWithItsInfo() async throws {
  let recorder = FakeRecorder()
  let playerRecorder = FakeRecorder()
  let recordingInfo = MemoryRecordingInfoSaver()
  let model = makeModel(
    recorder: recorder, playerRecorder: playerRecorder, recordingInfo: recordingInfo)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  model.mirrorCamera(false)
  model.placeCamera(CameraPlacement(x: 0, y: 0.5, width: 0.4))
  model.selectRecordingQuality(40)
  model.toggleRecording()
  let start = try #require(model.recordingStart)
  let folder = "Captiv/\(captureTimestamp(at: start))"
  #expect(recorder.paths == ["\(folder)/console"])
  #expect(playerRecorder.paths == ["\(folder)/player"])
  #expect(recorder.qualities == [0.4])
  #expect(playerRecorder.qualities == [0.4])
  recorder.start = start.addingTimeInterval(0.25)
  playerRecorder.start = start.addingTimeInterval(0.5)
  // Moving the camera once recording keeps the placement it started with.
  model.placeCamera(.standard)
  model.toggleRecording()
  #expect(!model.isRecording)
  #expect(recorder.calls == ["start", "stop"])
  #expect(playerRecorder.calls == ["start", "stop"])
  #expect(recordingInfo.saved.map(\.folder) == [folder])
  #expect(
    recordingInfo.saved.map(\.info) == [
      RecordingInfo(
        startedAt: start,
        console: RecordingInfo.Console(start: 0.25),
        player: RecordingInfo.Player(
          start: 0.5,
          camera: RecordingInfo.Camera(
            placement: CameraPlacement(x: 0, y: 0.5, width: 0.4), mirrored: false)
        )
      )
    ])
}

@Test func recordingInfoLeavesOutFilesThatCapturedNothing() async throws {
  let recorder = FakeRecorder()
  let playerRecorder = FakeRecorder()
  let recordingInfo = MemoryRecordingInfoSaver()
  let model = makeModel(
    recorder: recorder, playerRecorder: playerRecorder, recordingInfo: recordingInfo)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  model.toggleRecording()
  model.toggleRecording()
  #expect(recordingInfo.saved.isEmpty)
  model.toggleRecording()
  let start = try #require(model.recordingStart)
  playerRecorder.start = start.addingTimeInterval(0.5)
  model.toggleRecording()
  #expect(
    recordingInfo.saved.map(\.info) == [
      RecordingInfo(
        startedAt: start,
        player: RecordingInfo.Player(
          start: 0.5, camera: RecordingInfo.Camera(placement: .standard, mirrored: true)))
    ])
}

@Test func cameraAloneCanBeRecorded() async {
  let recorder = FakeRecorder()
  let playerRecorder = FakeRecorder()
  let model = makeModel(
    audioInputs: FakeCaptureInputs(list: [], defaultID: nil),
    videoInputs: FakeCaptureInputs(list: [], defaultID: nil),
    recorder: recorder,
    playerRecorder: playerRecorder
  )
  // With no input to play, camera access is first asked for once the camera is chosen.
  model.refresh()
  model.camera.select("cam")
  await model.checkAccess()
  model.startMonitoring()
  model.toggleRecording()
  #expect(model.isRecording)
  #expect(recorder.calls.isEmpty)
  #expect(playerRecorder.calls == ["start"])
}

@Test func recordingSizeIsBothFilesTogetherKeepingOneThatEnded() async throws {
  let recorder = FakeRecorder()
  let playerRecorder = FakeRecorder()
  let recordingInfo = MemoryRecordingInfoSaver()
  let model = makeModel(
    recorder: recorder, playerRecorder: playerRecorder, recordingInfo: recordingInfo)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  model.toggleRecording()
  let start = try #require(model.recordingStart)
  recorder.start = start.addingTimeInterval(0.25)
  playerRecorder.start = start.addingTimeInterval(0.5)
  recorder.bytes = 2048
  playerRecorder.bytes = 1024
  model.sampleRecording()
  #expect(model.recordedBytes == 3072)
  playerRecorder.bytes = nil
  recorder.bytes = 4096
  model.sampleRecording()
  #expect(model.isRecording)
  #expect(model.recordedBytes == 5120)
  recorder.bytes = nil
  model.sampleRecording()
  #expect(!model.isRecording)
  #expect(playerRecorder.calls == ["start"])
  #expect(recordingInfo.saved.map(\.info.console) == [RecordingInfo.Console(start: 0.25)])
  #expect(recordingInfo.saved.map(\.info.player?.start) == [0.5])
}

@Test func lostCameraStopsOnlyItsFile() async {
  let audioInputs = FakeCaptureInputs(list: [microphone], defaultID: "mic")
  let videoInputs = FakeCaptureInputs(list: [card], defaultID: "card")
  let cameraInputs = FakeCaptureInputs(list: [camera], defaultID: nil)
  let recorder = FakeRecorder()
  let playerRecorder = FakeRecorder()
  let model = makeModel(
    audioInputs: audioInputs,
    videoInputs: videoInputs,
    cameraInputs: cameraInputs,
    recorder: recorder,
    playerRecorder: playerRecorder
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  model.toggleRecording()
  cameraInputs.change(to: [], defaultID: nil)
  audioInputs.finish()
  videoInputs.finish()
  await model.watchInputs()
  #expect(model.isRecording)
  #expect(playerRecorder.calls == ["start", "stop"])
  #expect(recorder.calls == ["start"])
}

@Test func lostInputsStopOnlyTheirFileWhileCameraRecords() async {
  let recorder = FakeRecorder()
  let playerRecorder = FakeRecorder()
  let model = makeModel(recorder: recorder, playerRecorder: playerRecorder)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  model.toggleRecording()
  model.audio.select(nil)
  model.video.select(nil)
  #expect(model.isRecording)
  #expect(recorder.calls == ["start", "stop"])
  model.camera.select(nil)
  #expect(!model.isRecording)
  #expect(playerRecorder.calls == ["start", "stop"])
}

@Test func microphoneStartsWithNoneAndIsCapturedOnceChosen() async {
  let playerPlayback = RecordingPlayerPlayback()
  let settings = MemorySettingsStore()
  let model = makeModel(playerPlayback: playerPlayback, settings: settings)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.microphone.selectedID == nil)
  #expect(model.canPickMicrophone)
  model.microphone.select("mic")
  #expect(playerPlayback.shown == [Shown(camera: nil, microphone: "mic")])
  #expect(settings.saved.microphoneInput == .input(microphone))
  model.camera.select("cam")
  #expect(playerPlayback.shown.last == Shown(camera: "cam", microphone: "mic"))
}

@Test func cannotRecordMicrophoneWithoutMicrophonesUnlessOneWasChosen() async {
  let model = makeModel(microphoneInputs: unchangingInputs([]))
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(!model.canPickMicrophone)
  let disconnected = makeModel(
    microphoneInputs: unchangingInputs([]),
    settings: MemorySettingsStore(CaptureSettings(microphoneInput: .input(microphone)))
  )
  disconnected.refresh()
  await disconnected.checkAccess()
  disconnected.startMonitoring()
  #expect(disconnected.canPickMicrophone)
}

@Test func microphoneNeedsMicrophoneAccess() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    playerPlayback: playerPlayback,
    microphoneAccess: FakeCaptureAccess(allowed: false),
    settings: MemorySettingsStore(CaptureSettings(microphoneInput: .input(microphone)))
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.microphone.selectedID == "mic")
  #expect(model.canPickMicrophone)
  #expect(model.microphoneLacksAccess)
  #expect(playerPlayback.shown.isEmpty)
  model.microphone.select(nil)
  #expect(!model.microphoneLacksAccess)
}

@Test func microphoneAloneIsRecordedIntoThePlayersFileWithoutCamera() async throws {
  let playerRecorder = FakeRecorder()
  let recordingInfo = MemoryRecordingInfoSaver()
  let model = makeModel(playerRecorder: playerRecorder, recordingInfo: recordingInfo)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.microphone.select("mic")
  model.toggleRecording()
  #expect(playerRecorder.calls == ["start"])
  let start = try #require(model.recordingStart)
  playerRecorder.start = start.addingTimeInterval(0.5)
  model.microphone.select(nil)
  #expect(playerRecorder.calls == ["start", "stop"])
  #expect(model.isRecording)
  model.toggleRecording()
  #expect(recordingInfo.saved.map(\.info.player) == [RecordingInfo.Player(start: 0.5)])
}

@Test func lostCameraKeepsPlayersFileWhileMicrophoneRecords() async {
  let cameraInputs = FakeCaptureInputs(list: [camera], defaultID: nil)
  let playerPlayback = RecordingPlayerPlayback()
  let playerRecorder = FakeRecorder()
  let model = makeModel(
    audioInputs: unchangingInputs([microphone]),
    videoInputs: unchangingInputs([card]),
    cameraInputs: cameraInputs,
    playerPlayback: playerPlayback,
    playerRecorder: playerRecorder
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.camera.select("cam")
  model.microphone.select("mic")
  model.toggleRecording()
  cameraInputs.change(to: [], defaultID: nil)
  await model.watchInputs()
  #expect(model.isRecording)
  #expect(playerRecorder.calls == ["start"])
  #expect(playerPlayback.shown.last == Shown(camera: nil, microphone: "mic"))
}

@Test func audioIsPlayingOnlyWithMicrophoneAccessAndAnInput() async {
  let model = makeModel()
  #expect(!model.isPlayingAudio)
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.isPlayingAudio)
  model.audio.select(nil)
  #expect(!model.isPlayingAudio)
  let denied = makeModel(microphoneAccess: FakeCaptureAccess(allowed: false))
  denied.refresh()
  await denied.checkAccess()
  denied.startMonitoring()
  #expect(!denied.isPlayingAudio)
}

@Test func microphoneIsCapturedOnlyWithMicrophoneAccessOnceChosen() async {
  let model = makeModel()
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(!model.isCapturingMicrophone)
  model.microphone.select("mic")
  #expect(model.isCapturingMicrophone)
  let denied = makeModel(
    microphoneAccess: FakeCaptureAccess(allowed: false),
    settings: MemorySettingsStore(CaptureSettings(microphoneInput: .input(microphone)))
  )
  denied.refresh()
  await denied.checkAccess()
  denied.startMonitoring()
  #expect(!denied.isCapturingMicrophone)
}

/// A model whose microphone offers stereo and mono, starting in the given one, with the microphone selected.
private func makeModelWithMicrophoneModes(
  active: String = "mono",
  playerPlayback: RecordingPlayerPlayback = RecordingPlayerPlayback(),
  settings: MemorySettingsStore = MemorySettingsStore()
) async -> CaptureModel {
  let model = makeModel(
    audioModes: FakeAudioModes(modes: ["mic": [stereo, mono]], active: ["mic": active]),
    playerPlayback: playerPlayback,
    settings: settings
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  model.microphone.select("mic")
  return model
}

@Test func selectingMicrophoneListsItsModesAndCapturesItsActiveOne() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = await makeModelWithMicrophoneModes(playerPlayback: playerPlayback)
  #expect(model.microphoneModes == [stereo, mono])
  #expect(model.selectedMicrophoneMode == mono)
  #expect(playerPlayback.shown == [Shown(camera: nil, microphone: "mic", microphoneMode: "mono")])
}

@Test func selectingMicrophoneModeCapturesItAndSavesItApartFromAudioModes() async {
  let playerPlayback = RecordingPlayerPlayback()
  let settings = MemorySettingsStore()
  let model = await makeModelWithMicrophoneModes(playerPlayback: playerPlayback, settings: settings)
  model.selectMicrophoneMode("stereo")
  #expect(
    playerPlayback.shown.last == Shown(camera: nil, microphone: "mic", microphoneMode: "stereo"))
  #expect(settings.saved.microphoneModes == ["mic": AudioModeSetting(stereo)])
  #expect(settings.saved.audioModes.isEmpty)
}

@Test func microphoneModePartsListWhatTheChoicesBeforeThemOffer() async {
  let model = await makeModelWithMicrophoneModes()
  #expect(model.microphoneSampleRates == [48000, 44100])
  #expect(model.microphoneChannelCounts == [1])
  #expect(model.microphoneBitDepths == [32])
}

@Test func selectingMicrophoneModePartsKeepsTheOthersAsNearAsOffered() async {
  let model = await makeModelWithMicrophoneModes()
  model.selectMicrophoneSampleRate(48000)
  #expect(model.selectedMicrophoneModeID == "stereo")
  model.selectMicrophoneChannelCount(2)
  #expect(model.selectedMicrophoneModeID == "stereo")
  model.selectMicrophoneBitDepth(16)
  #expect(model.selectedMicrophoneModeID == "stereo")
}

@Test func microphoneModePartsNeedASelectedMode() async {
  let model = makeModel()
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.microphoneSampleRates.isEmpty)
  #expect(model.microphoneChannelCounts.isEmpty)
  #expect(model.microphoneBitDepths.isEmpty)
  model.selectMicrophoneSampleRate(48000)
  model.selectMicrophoneChannelCount(2)
  model.selectMicrophoneBitDepth(16)
  #expect(model.selectedMicrophoneModeID == nil)
}

@Test func selectingSameMicrophoneKeepsChosenModeAndNoneClearsModes() async {
  let model = await makeModelWithMicrophoneModes()
  model.selectMicrophoneMode("stereo")
  model.microphone.select("mic")
  #expect(model.selectedMicrophoneModeID == "stereo")
  model.microphone.select(nil)
  #expect(model.microphoneModes.isEmpty)
  #expect(model.selectedMicrophoneModeID == nil)
}

@Test func refreshRestoresSavedMicrophoneModeOrItsClosest() async {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    audioModes: FakeAudioModes(modes: ["mic": [stereo, mono]], active: ["mic": "mono"]),
    playerPlayback: playerPlayback,
    settings: MemorySettingsStore(
      CaptureSettings(
        microphoneInput: .input(microphone),
        microphoneModes: [
          "mic": AudioModeSetting(sampleRate: 48000, channelCount: 1, bitDepth: 24)
        ]
      )
    )
  )
  model.refresh()
  await model.checkAccess()
  model.startMonitoring()
  #expect(model.selectedMicrophoneModeID == "stereo")
  #expect(playerPlayback.shown == [Shown(camera: nil, microphone: "mic", microphoneMode: "stereo")])
}

@Test func cameraPreviewStartsMirrored() {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(playerPlayback: playerPlayback)
  #expect(model.mirrorsCamera)
  #expect(playerPlayback.mirrored == [true])
}

@Test func mirroringCameraPreviewSavesIt() {
  let playerPlayback = RecordingPlayerPlayback()
  let settings = MemorySettingsStore()
  let model = makeModel(playerPlayback: playerPlayback, settings: settings)
  model.mirrorCamera(false)
  #expect(!model.mirrorsCamera)
  #expect(playerPlayback.mirrored == [true, false])
  #expect(settings.saved.mirrorsCamera == false)
}

@Test func cameraPreviewMirroringIsRestored() {
  let playerPlayback = RecordingPlayerPlayback()
  let model = makeModel(
    playerPlayback: playerPlayback,
    settings: MemorySettingsStore(CaptureSettings(mirrorsCamera: false))
  )
  #expect(!model.mirrorsCamera)
  #expect(playerPlayback.mirrored == [false])
}
