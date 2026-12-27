import SwiftUI

/// Captiv's window: a regular page, such as capture setup, or a page filling the window, such as the monitor while
/// monitoring, with the window's buttons hiding along with that page's controls.
///
/// The inputs are listed from the start, and listed again whenever one connects or disconnects.
public struct ContentView: View {
  private let model: CaptureModel
  private let controls: ControlsVisibility

  public init(model: CaptureModel, controls: ControlsVisibility) {
    self.model = model
    self.controls = controls
  }

  public var body: some View {
    Group {
      if model.isMonitoring {
        MonitorView(model: model, controls: controls)
      } else {
        CaptureSetupView(model: model)
      }
    }
    .frame(minWidth: 640, minHeight: 360)
    .windowButtonsHidden(model.isMonitoring && !controls.isVisible)
    .background(WindowCloseGuard(model: model))
    .task {
      model.refresh()
      await model.watchInputs()
    }
  }
}

#Preview {
  ContentView(
    model: CaptureModel(
      audioInputs: StaticCaptureInputs(list: "Capture Card,MacBook Air Microphone"),
      videoInputs: StaticCaptureInputs(list: "Capture Card,FaceTime HD Camera"),
      cameraInputs: StaticCaptureInputs(list: "Capture Card,FaceTime HD Camera"),
      microphoneInputs: StaticCaptureInputs(list: "Capture Card,MacBook Air Microphone"),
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
      microphoneAccess: FixedCaptureAccess(allowed: true),
      cameraAccess: FixedCaptureAccess(allowed: true),
      settings: InertSettingsStore()
    ),
    controls: ControlsVisibility(hideDelay: .seconds(3))
  )
}
