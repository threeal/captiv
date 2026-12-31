import CaptivDevices
import CaptivKit
import SwiftUI

/// Captiv's one window. Being its only scene, the app quits once it closes, which also ends the capture, asking first
/// while recording.
@main
struct CaptivApp: App {
  @NSApplicationDelegateAdaptor private var quitConfirmation: QuitConfirmation
  @State private var model = makeCaptureModel()
  @State private var recordings = makeRecordingLibrary()
  @State private var screenshots = makeScreenshotLibrary()
  @State private var controls = ControlsVisibility(hideDelay: pointerHideDelay())

  var body: some Scene {
    Window("Captiv", id: "viewer") {
      ContentView(
        model: model, recordings: recordings, screenshots: screenshots, controls: controls
      )
      .onAppear { quitConfirmation.model = model }
    }
    .windowBackgroundDragBehavior(.enabled)
    .defaultSize(width: 960, height: 540)
  }
}

/// Whether the UI tests run Captiv on stand-ins, listing fake inputs in `CAPTIV_AUDIO_INPUTS` or `CAPTIV_VIDEO_INPUTS`.
private func usesStandIns() -> Bool {
  let environment = ProcessInfo.processInfo.environment
  return environment["CAPTIV_AUDIO_INPUTS"] != nil || environment["CAPTIV_VIDEO_INPUTS"] != nil
}

/// Captures from the Mac's real inputs and shows its real cameras, keeps it awake, and keeps the settings between
/// sessions, unless running on stand-ins, with the fake video inputs also listed as cameras, access allowed unless
/// `CAPTIV_MICROPHONE_ACCESS` or `CAPTIV_CAMERA_ACCESS` is `denied`, and no settings kept.
private func makeCaptureModel() -> CaptureModel {
  let environment = ProcessInfo.processInfo.environment
  let audioList = environment["CAPTIV_AUDIO_INPUTS"]
  let videoList = environment["CAPTIV_VIDEO_INPUTS"]
  if usesStandIns() {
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
      recordingInfo: InertRecordingInfoSaver(),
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
    recordingInfo: MoviesRecordingInfoSaver(),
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

/// Lists and plays the recordings in the Movies folder, keeping how each plays in the saved preferences, unless running
/// on stand-ins, which list a few sample ones instead, playing nothing and keeping no preferences.
private func makeRecordingLibrary() -> RecordingLibrary {
  if usesStandIns() {
    return RecordingLibrary(store: SampleRecordings(), playback: SilentRecordingPlayback())
  }
  return RecordingLibrary(
    store: MoviesRecordingStore(), playback: MoviesRecordingPlayback(),
    preferences: UserDefaultsPlaybackPreferences())
}

/// Shows the screenshots in the Pictures folder, unless running on stand-ins, which show a few sample ones instead.
private func makeScreenshotLibrary() -> ScreenshotLibrary {
  if usesStandIns() {
    return ScreenshotLibrary(store: SampleScreenshots())
  }
  return ScreenshotLibrary(store: PicturesScreenshotStore())
}

/// How long the pointer stays still over the monitor before hiding: 3 seconds, unless the UI tests give another
/// number of seconds in `CAPTIV_POINTER_HIDE_DELAY`.
private func pointerHideDelay() -> Duration {
  let seconds = ProcessInfo.processInfo.environment["CAPTIV_POINTER_HIDE_DELAY"].flatMap(
    Double.init)
  return .seconds(seconds ?? 3)
}
