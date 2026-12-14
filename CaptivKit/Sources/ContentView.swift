import AppKit
import SwiftUI

/// The app's only screen: the video input's picture filling the window, with the settings panel in its middle and the
/// selected camera in a small preview at its bottom right.
///
/// The panel hides with Esc or a click outside it, and shows again with a click anywhere, or through the app's Settings
/// command, which shows the same given visibility. It can't hide while no video shows, since there would be nothing
/// behind it. While it's hidden, the pointer hides once it stays still.
/// Pressing R starts or stops recording, and pressing S saves a screenshot, both confirmed at the top.
public struct ContentView: View {
  /// How far, in points, the mouse may move between pressing and releasing for it to count as a click rather than a drag.
  private static let clickTolerance = 4.0

  /// How much of the window's width and height the camera preview may take up.
  private static let cameraPreviewScale = 0.25

  private let model: CaptureModel
  private let panel: PanelVisibility

  /// Where the mouse was pressed on the picture, in screen coordinates, while it's held.
  @State private var clickStart: NSPoint?

  public init(model: CaptureModel, panel: PanelVisibility) {
    self.model = model
    self.panel = panel
  }

  /// Whether the panel shows, which it always does while no video shows.
  private var isPanelShown: Bool {
    panel.isVisible || !model.isShowingVideo
  }

  public var body: some View {
    ZStack {
      Color.black
        .ignoresSafeArea()
      VideoPreviewView(preview: model.preview)
        .ignoresSafeArea()
      if model.isShowingCamera {
        cameraPreview
      }
      Color.clear
        .contentShape(.rect)
        .ignoresSafeArea()
        .gesture(WindowDragGesture())
        .simultaneousGesture(clickGesture)
      if isPanelShown {
        SettingsPanel(model: model)
          .frame(maxWidth: 520, maxHeight: 560)
          .padding(.horizontal, 24)
          .padding(.vertical, 56)
          .transition(.opacity)
      }
      VStack(spacing: 8) {
        if let start = model.recordingStart {
          RecordingIndicator(model: model, start: start)
        }
        if model.savedScreenshots > 0 {
          ScreenshotConfirmation()
            .id(model.savedScreenshots)
        }
      }
      .frame(maxHeight: .infinity, alignment: .top)
      .padding(.top, 16)
    }
    .animation(.easeInOut(duration: 0.25), value: isPanelShown)
    .background {
      Group {
        Button("Hide Settings") { panel.hide(canHide: model.isShowingVideo) }
          .keyboardShortcut(.escape, modifiers: [])
        Button("Toggle Recording") { model.toggleRecording() }
          .keyboardShortcut("r", modifiers: [])
        Button("Save Screenshot") { Task { await model.saveScreenshot() } }
          .keyboardShortcut("s", modifiers: [])
      }
      .opacity(0)
      .accessibilityHidden(true)
    }
    .onContinuousHover { phase in
      switch phase {
      case .active:
        clickStart = nil
        panel.pointerMoved()
      case .ended:
        panel.pointerLeft()
      }
    }
    .onChange(of: panel.pointerHides) {
      NSCursor.setHiddenUntilMouseMoves(true)
    }
    .frame(minWidth: 480, minHeight: 270)
    .environment(\.colorScheme, .dark)
    .task {
      await model.checkAccess()
      model.refresh()
      await model.watchInputs()
    }
  }
}

extension ContentView {
  /// The camera in its picture's shape, as large as fits in a part of the window, at the bottom right corner.
  private var cameraPreview: some View {
    VideoPreviewView(preview: model.cameraPreview)
      .aspectRatio(model.cameraAspectRatio, contentMode: .fit)
      .clipShape(.rect(cornerRadius: 12))
      .accessibilityElement()
      .accessibilityIdentifier("Camera preview")
      .containerRelativeFrame([.horizontal, .vertical], alignment: .bottomTrailing) { length, _ in
        length * Self.cameraPreviewScale
      }
      .padding(16)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
      .ignoresSafeArea()
  }

  /// Hides or shows the panel when the mouse is pressed and released on the picture without moving, measured on
  /// screen since dragging the window keeps the mouse still within it.
  private var clickGesture: some Gesture {
    DragGesture(minimumDistance: 0)
      .onChanged { _ in
        if clickStart == nil {
          clickStart = NSEvent.mouseLocation
        }
      }
      .onEnded { _ in
        if let clickStart {
          let end = NSEvent.mouseLocation
          if hypot(end.x - clickStart.x, end.y - clickStart.y) < Self.clickTolerance {
            panel.toggle(canHide: model.isShowingVideo)
          }
        }
        clickStart = nil
      }
  }
}

#Preview {
  ContentView(
    model: CaptureModel(
      audioInputs: StaticCaptureInputs(list: "Capture Card,MacBook Air Microphone"),
      videoInputs: StaticCaptureInputs(list: "Capture Card,FaceTime HD Camera"),
      cameraInputs: StaticCaptureInputs(list: "Capture Card,FaceTime HD Camera"),
      audioModes: SampleAudioModes(),
      videoModes: SampleVideoModes(),
      playback: SilentCapturePlayback(),
      cameraPlayback: BlankCameraPlayback(),
      recorder: InertRecorder(),
      screenshots: InertScreenshotSaver(),
      preview: BlankVideoPreview(),
      cameraPreview: BlankVideoPreview(),
      levels: FixedAudioLevel(decibels: -12),
      sleepBlocker: InertSleepBlocker(),
      microphoneAccess: FixedCaptureAccess(allowed: true),
      cameraAccess: FixedCaptureAccess(allowed: true),
      settings: InertSettingsStore()
    ),
    panel: PanelVisibility(pointerHideDelay: .seconds(3))
  )
}
