import CaptivDevices
import CaptivKit
import SwiftUI

/// Captiv's one window. Being its only scene, the app quits once it closes, which also ends the capture.
@main
struct CaptivApp: App {
  @State private var model = makeCaptureModel()

  var body: some Scene {
    Window("Captiv", id: "viewer") {
      ContentView(model: model, controlsHideDelay: controlsHideDelay())
    }
    .windowStyle(.hiddenTitleBar)
    .windowBackgroundDragBehavior(.enabled)
    .defaultSize(width: 960, height: 540)
  }
}

/// Captures from the Mac's real inputs and keeps it awake, unless the UI tests list fake inputs in
/// `CAPTIV_AUDIO_INPUTS` or `CAPTIV_VIDEO_INPUTS`, with access allowed unless `CAPTIV_MICROPHONE_ACCESS`
/// or `CAPTIV_CAMERA_ACCESS` is `denied`.
private func makeCaptureModel() -> CaptureModel {
  let environment = ProcessInfo.processInfo.environment
  let audioList = environment["CAPTIV_AUDIO_INPUTS"]
  let videoList = environment["CAPTIV_VIDEO_INPUTS"]
  if audioList != nil || videoList != nil {
    return CaptureModel(
      audioInputs: StaticCaptureInputs(list: audioList ?? ""),
      videoInputs: StaticCaptureInputs(list: videoList ?? ""),
      videoModes: SampleVideoModes(),
      playback: SilentCapturePlayback(),
      recorder: InertRecorder(),
      screenshots: InertScreenshotSaver(),
      preview: BlankVideoPreview(),
      levels: FixedAudioLevel(decibels: -12),
      sleepBlocker: InertSleepBlocker(),
      microphoneAccess: FixedCaptureAccess(
        allowed: environment["CAPTIV_MICROPHONE_ACCESS"] != "denied"),
      cameraAccess: FixedCaptureAccess(allowed: environment["CAPTIV_CAMERA_ACCESS"] != "denied")
    )
  }
  let session = CaptureSession()
  return CaptureModel(
    audioInputs: CaptureInputDiscovery.audio,
    videoInputs: CaptureInputDiscovery.video,
    videoModes: VideoModeDiscovery(),
    playback: session,
    recorder: session,
    screenshots: session,
    preview: session,
    levels: session,
    sleepBlocker: ActivitySleepBlocker(),
    microphoneAccess: SystemCaptureAccess.microphone,
    cameraAccess: SystemCaptureAccess.camera
  )
}

/// How long the controls wait before hiding: 3 seconds, unless the UI tests give another number of seconds in `CAPTIV_CONTROLS_HIDE_DELAY`.
private func controlsHideDelay() -> Duration {
  let seconds = ProcessInfo.processInfo.environment["CAPTIV_CONTROLS_HIDE_DELAY"].flatMap(
    Double.init)
  return .seconds(seconds ?? 3)
}
