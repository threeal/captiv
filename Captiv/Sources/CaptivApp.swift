import CaptivDevices
import CaptivKit
import SwiftUI

/// Captiv's one window. Being its only scene, the app quits once it closes, which also ends the capture, asking first
/// while recording.
@main
struct CaptivApp: App {
  @NSApplicationDelegateAdaptor private var quitConfirmation: QuitConfirmation
  @State private var model = makeCaptureModel()
  @State private var panel = PanelVisibility(pointerHideDelay: pointerHideDelay())

  var body: some Scene {
    Window("Captiv", id: "viewer") {
      ContentView(model: model, panel: panel)
        .onAppear { quitConfirmation.model = model }
    }
    .commands {
      CommandGroup(replacing: .appSettings) {
        Button("Settings…") { panel.show() }
          .keyboardShortcut(",")
      }
    }
    .windowStyle(.hiddenTitleBar)
    .windowBackgroundDragBehavior(.enabled)
    .defaultSize(width: 960, height: 540)
  }
}

/// Captures from the Mac's real inputs and shows its real cameras, keeps it awake, and keeps the settings between
/// sessions, unless the UI tests list fake inputs in `CAPTIV_AUDIO_INPUTS` or `CAPTIV_VIDEO_INPUTS`, the video ones also
/// listed as cameras, with access allowed unless `CAPTIV_MICROPHONE_ACCESS` or `CAPTIV_CAMERA_ACCESS` is `denied`, and
/// no settings kept.
private func makeCaptureModel() -> CaptureModel {
  let environment = ProcessInfo.processInfo.environment
  let audioList = environment["CAPTIV_AUDIO_INPUTS"]
  let videoList = environment["CAPTIV_VIDEO_INPUTS"]
  if audioList != nil || videoList != nil {
    return CaptureModel(
      audioInputs: StaticCaptureInputs(list: audioList ?? ""),
      videoInputs: StaticCaptureInputs(list: videoList ?? ""),
      cameraInputs: StaticCaptureInputs(list: videoList ?? ""),
      microphoneInputs: StaticCaptureInputs(list: audioList ?? ""),
      audioModes: SampleAudioModes(),
      videoModes: SampleVideoModes(),
      playback: SilentCapturePlayback(),
      playerPlayback: BlankPlayerPlayback(),
      recorder: InertRecorder(),
      playerRecorder: InertRecorder(),
      screenshots: InertScreenshotSaver(),
      preview: BlankVideoPreview(),
      cameraPreview: BlankVideoPreview(),
      levels: FixedAudioLevel(decibels: -12),
      microphoneLevels: FixedAudioLevel(decibels: -24),
      sleepBlocker: InertSleepBlocker(),
      microphoneAccess: FixedCaptureAccess(
        allowed: environment["CAPTIV_MICROPHONE_ACCESS"] != "denied"),
      cameraAccess: FixedCaptureAccess(allowed: environment["CAPTIV_CAMERA_ACCESS"] != "denied"),
      settings: InertSettingsStore()
    )
  }
  let session = CaptureSession()
  let playerSession = PlayerSession()
  return CaptureModel(
    audioInputs: CaptureInputDiscovery.audio,
    videoInputs: CaptureInputDiscovery.video,
    cameraInputs: CaptureInputDiscovery.video,
    microphoneInputs: CaptureInputDiscovery.audio,
    audioModes: AudioModeDiscovery(),
    videoModes: VideoModeDiscovery(),
    playback: session,
    playerPlayback: playerSession,
    recorder: session,
    playerRecorder: playerSession,
    screenshots: session,
    preview: session,
    cameraPreview: playerSession,
    levels: session,
    microphoneLevels: playerSession,
    sleepBlocker: ActivitySleepBlocker(),
    microphoneAccess: SystemCaptureAccess.microphone,
    cameraAccess: SystemCaptureAccess.camera,
    settings: UserDefaultsSettingsStore()
  )
}

/// How long the pointer stays still before hiding while the panel is hidden: 3 seconds, unless the UI tests give another
/// number of seconds in `CAPTIV_POINTER_HIDE_DELAY`.
private func pointerHideDelay() -> Duration {
  let seconds = ProcessInfo.processInfo.environment["CAPTIV_POINTER_HIDE_DELAY"].flatMap(
    Double.init)
  return .seconds(seconds ?? 3)
}
