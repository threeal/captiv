import SwiftUI

/// Captiv's window: regular pages chosen in a sidebar, capture setup, the recordings, and the screenshots, or a page
/// filling the window, the monitor while monitoring, a recording while playing one, or a screenshot while viewing one,
/// with the window's buttons hiding along with that page's controls.
///
/// The inputs are listed from the start, and listed again whenever one connects or disconnects.
public struct ContentView: View {
  /// A regular page, chosen in the sidebar.
  public enum Page: Hashable {
    case capture, recordings, screenshots
  }

  private let model: CaptureModel
  private let recordings: RecordingLibrary
  private let screenshots: ScreenshotLibrary
  private let controls: ControlsVisibility

  /// The page chosen in the sidebar, which is capture setup while none is.
  @State private var page: Page?

  /// Captiv's window, starting on the given page.
  public init(
    model: CaptureModel, recordings: RecordingLibrary, screenshots: ScreenshotLibrary,
    controls: ControlsVisibility, page: Page = .capture
  ) {
    self.model = model
    self.recordings = recordings
    self.screenshots = screenshots
    self.controls = controls
    _page = State(initialValue: page)
  }

  public var body: some View {
    Group {
      if model.isMonitoring {
        MonitorView(model: model, controls: controls)
      } else if let player = recordings.player {
        RecordingPlayerView(player: player, controls: controls, back: recordings.closePlayer)
      } else if let screenshot = screenshots.viewed {
        ScreenshotView(library: screenshots, screenshot: screenshot, controls: controls)
      } else {
        NavigationSplitView {
          List(selection: $page) {
            Label("Capture", systemImage: "video").tag(Page.capture)
            Label("Recordings", systemImage: "film.stack").tag(Page.recordings)
            Label("Screenshots", systemImage: "photo.on.rectangle").tag(Page.screenshots)
          }
          .navigationSplitViewColumnWidth(min: 160, ideal: 180)
        } detail: {
          switch page {
          case .recordings:
            RecordingsView(library: recordings)
          case .screenshots:
            ScreenshotsView(library: screenshots)
          default:
            CaptureSetupView(model: model)
          }
        }
      }
    }
    .frame(minWidth: 640, minHeight: 360)
    .windowButtonsHidden(
      (model.isMonitoring || recordings.player != nil || screenshots.viewed != nil)
        && !controls.isVisible
    )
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
    recordings: RecordingLibrary(store: SampleRecordings(), playback: SilentRecordingPlayback()),
    screenshots: ScreenshotLibrary(store: SampleScreenshots()),
    controls: ControlsVisibility(hideDelay: .seconds(3))
  )
}
