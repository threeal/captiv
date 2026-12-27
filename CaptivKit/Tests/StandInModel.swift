@testable import CaptivKit

/// A model of Captiv's stand-in inputs, as the UI tests launch it with, listing the given comma-separated names as both
/// audio inputs and microphones, and as both video inputs and cameras, with each kind of access allowed or denied.
func makeStandInModel(
  audioInputs: String = "", videoInputs: String = "", microphoneAccess: Bool = true,
  cameraAccess: Bool = true
) -> CaptureModel {
  CaptureModel(
    audioInputs: StaticCaptureInputs(list: audioInputs),
    videoInputs: StaticCaptureInputs(list: videoInputs),
    cameraInputs: StaticCaptureInputs(list: videoInputs),
    microphoneInputs: StaticCaptureInputs(list: audioInputs),
    audioModes: SampleAudioModes(),
    videoModes: SampleVideoModes(),
    playback: SilentCapturePlayback(),
    playerPlayback: BlankPlayerPlayback(),
    recorder: InertRecorder(),
    playerRecorder: InertRecorder(),
    recordingInfo: InertRecordingInfoSaver(),
    screenshots: InertScreenshotSaver(),
    preview: BlankVideoPreview(),
    cameraPreview: BlankVideoPreview(),
    levels: FixedAudioLevel(decibels: -12),
    microphoneLevels: FixedAudioLevel(decibels: -24),
    sleepBlocker: InertSleepBlocker(),
    microphoneAccess: FixedCaptureAccess(allowed: microphoneAccess),
    cameraAccess: FixedCaptureAccess(allowed: cameraAccess),
    settings: InertSettingsStore()
  )
}
