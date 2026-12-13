import AppKit
import SwiftUI

/// The app's only screen: the video input's picture filling the window, with the controls floating near its bottom,
/// and messages in its center when there's nothing to capture or access is denied.
///
/// The controls hide once the mouse has been still for a while, and come back when it moves.
/// Clicking the picture without dragging, or pressing H, hides or shows them at once.
/// Pressing S saves a screenshot, confirmed briefly at the top.
public struct ContentView: View {
  /// The Camera section of System Settings' Privacy & Security.
  private static let cameraSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
  )!

  /// The Microphone section of System Settings' Privacy & Security.
  private static let microphoneSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
  )!

  /// How far, in points, the mouse may move between pressing and releasing for it to count as a click rather than a drag.
  private static let clickTolerance = 4.0

  private let model: CaptureModel
  @State private var controls: ControlsVisibility
  @State private var isPointerInside = false

  /// Where the mouse was pressed on the picture, in screen coordinates, while it's held.
  @State private var clickStart: NSPoint?

  public init(model: CaptureModel, controlsHideDelay: Duration = .seconds(3)) {
    self.model = model
    _controls = State(initialValue: ControlsVisibility(hideDelay: controlsHideDelay))
  }

  public var body: some View {
    ZStack {
      Color.black
        .ignoresSafeArea()
      VideoPreviewView(preview: model.preview)
        .ignoresSafeArea()
      Color.clear
        .contentShape(.rect)
        .ignoresSafeArea()
        .gesture(WindowDragGesture())
        .simultaneousGesture(clickGesture)
      VStack(spacing: 24) {
        if model.hasCameraAccess == false {
          AccessMessage(
            text: "Captiv needs camera access to show the capture card's picture.",
            settingsURL: Self.cameraSettingsURL
          )
        }
        if model.hasMicrophoneAccess == false {
          AccessMessage(
            text: "Captiv needs microphone access to play the capture card's audio.",
            settingsURL: Self.microphoneSettingsURL
          )
        }
        if model.audio.inputs.isEmpty && model.video.inputs.isEmpty {
          Text("No capture device connected.")
        }
      }
      if controls.isVisible && (model.canPlayAudio || model.canPlayVideo) {
        ControlPanel(model: model)
          .onHover { controls.setPointerOverControls($0) }
          .frame(maxHeight: .infinity, alignment: .bottom)
          .padding([.horizontal, .bottom], 24)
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
    .animation(.easeInOut(duration: 0.25), value: controls.isVisible)
    .background {
      Group {
        Button("Toggle Controls") { controls.toggle() }
          .keyboardShortcut("h", modifiers: [])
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
        isPointerInside = true
        clickStart = nil
        controls.show()
      case .ended:
        isPointerInside = false
      }
    }
    .onChange(of: controls.isVisible) { _, isVisible in
      if !isVisible && isPointerInside {
        NSCursor.setHiddenUntilMouseMoves(true)
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) {
      _ in
      controls.setMenuOpen(true)
    }
    .onReceive(NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification)) { _ in
      controls.setMenuOpen(false)
    }
    .onAppear { controls.show() }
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
  /// Toggles the controls when the mouse is pressed and released on the picture without moving,
  /// measured on screen since dragging the window keeps the mouse still within it.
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
            controls.toggle()
          }
        }
        clickStart = nil
      }
  }
}

/// Says which access Captiv needs, with a link to where it's allowed.
private struct AccessMessage: View {
  let text: String
  let settingsURL: URL

  var body: some View {
    VStack(spacing: 8) {
      Text(text)
      Link("Open Privacy & Security Settings", destination: settingsURL)
    }
  }
}

#Preview {
  ContentView(
    model: CaptureModel(
      audioInputs: StaticCaptureInputs(list: "Capture Card,MacBook Air Microphone"),
      videoInputs: StaticCaptureInputs(list: "Capture Card,FaceTime HD Camera"),
      videoModes: SampleVideoModes(),
      playback: SilentCapturePlayback(),
      recorder: InertRecorder(),
      screenshots: InertScreenshotSaver(),
      preview: BlankVideoPreview(),
      levels: FixedAudioLevel(decibels: -12),
      sleepBlocker: InertSleepBlocker(),
      microphoneAccess: FixedCaptureAccess(allowed: true),
      cameraAccess: FixedCaptureAccess(allowed: true)
    )
  )
}
