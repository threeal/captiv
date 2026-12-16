import AppKit
import SwiftUI

/// The app's only screen: the video input's picture filling the window, with the settings panel in its middle and the
/// selected camera in a small preview on the picture, moved by dragging it and resized by dragging its corners.
///
/// The panel hides with Esc or a click outside it, whatever is showing behind it, and shows again with a click anywhere,
/// or through the app's Settings command, which shows the same given visibility. While it's hidden, the pointer hides
/// once it stays still.
/// Pressing R starts or stops recording, and pressing S saves a screenshot, both confirmed at the top.
public struct ContentView: View {
  /// How far, in points, the mouse may move between pressing and releasing for it to count as a click rather than a drag.
  private static let clickTolerance = 4.0

  /// How large, in points, each corner of the camera preview that resizes it is.
  private static let cornerSize = 20.0

  private let model: CaptureModel
  private let panel: PanelVisibility

  /// Where the mouse was pressed on the picture, in screen coordinates, while it's held.
  @State private var clickStart: NSPoint?

  /// Where the camera preview is being dragged to, while the mouse is held on it.
  @State private var draggedPlacement: CameraPlacement?

  public init(model: CaptureModel, panel: PanelVisibility) {
    self.model = model
    self.panel = panel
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
      if model.isShowingCamera {
        cameraPreview
      }
      // The levels keep clear of the window's buttons at the top leading corner.
      TopBarLayout {
        VStack(spacing: TopBarLayout.spacing) {
          if let start = model.recordingStart {
            RecordingIndicator(model: model, start: start)
          }
          if model.savedScreenshots > 0 {
            ScreenshotConfirmation()
              .id(model.savedScreenshots)
          }
        }
        HStack(spacing: TopBarLayout.spacing) {
          if model.isPlayingAudio {
            AudioLevelBadge(
              systemImage: "speaker.wave.2.fill", levels: model.levels, label: "Audio level",
              sample: model.sampleLevel)
          }
          if model.isCapturingMicrophone {
            AudioLevelBadge(
              systemImage: "mic.fill", levels: model.microphoneLevels, label: "Microphone level",
              sample: model.sampleMicrophoneLevel)
          }
        }
      }
      .frame(maxHeight: .infinity, alignment: .top)
      .padding([.top, .horizontal], 16)
      if panel.isVisible {
        SettingsPanel(model: model)
          .frame(maxWidth: 520, maxHeight: 560)
          .padding(.horizontal, 24)
          .padding(.vertical, 56)
          .transition(.opacity)
      }
    }
    .animation(.easeInOut(duration: 0.25), value: panel.isVisible)
    .background {
      Group {
        Button("Hide Settings") { panel.hide() }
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
    .background(WindowCloseGuard(model: model))
    .task {
      model.refresh()
      await model.checkAccess()
      await model.watchInputs()
    }
  }
}

extension ContentView {
  /// The camera in its picture's shape, placed on the video input's picture, or on the whole window while that isn't
  /// showing, following the mouse while it's dragged.
  private var cameraPreview: some View {
    GeometryReader { proxy in
      let picture = CameraPlacement.pictureFrame(
        aspectRatio: model.videoAspectRatio, in: proxy.size)
      let aspectRatio = model.cameraAspectRatio
      let frame = (draggedPlacement ?? model.cameraPlacement).frame(
        in: picture, aspectRatio: aspectRatio)
      VideoPreviewView(preview: model.cameraPreview)
        .clipShape(.rect(cornerRadius: 12))
        .contentShape(.rect)
        .pointerStyle(.grabIdle)
        .gesture(
          placementGesture { start, translation in
            start.moved(by: translation, in: picture, aspectRatio: aspectRatio)
          }
        )
        .overlay {
          ForEach(CameraPlacement.Corner.allCases, id: \.self) { corner in
            Color.clear
              .frame(width: Self.cornerSize, height: Self.cornerSize)
              .contentShape(.rect)
              .pointerStyle(.frameResize(position: corner.framePosition))
              .gesture(
                placementGesture { start, translation in
                  start.resized(
                    dragging: corner, by: translation, in: picture, aspectRatio: aspectRatio)
                }
              )
              .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner.alignment)
          }
        }
        .accessibilityElement()
        .accessibilityIdentifier("Camera preview")
        .frame(width: frame.width, height: frame.height)
        .position(x: frame.midX, y: frame.midY)
    }
    .ignoresSafeArea()
  }

  /// Moves or resizes the camera preview through the given change from where it's placed as the mouse drags it, placing
  /// it by the whole drag once released, or hides or shows the panel when it's released without moving, like a click on
  /// the picture.
  ///
  /// The placement itself only changes once released, so each step of the drag starts from it.
  private func placementGesture(
    _ change: @escaping (CameraPlacement, CGSize) -> CameraPlacement
  ) -> some Gesture {
    DragGesture(minimumDistance: 0, coordinateSpace: .global)
      .onChanged { value in
        draggedPlacement = change(model.cameraPlacement, value.translation)
      }
      .onEnded { value in
        if hypot(value.translation.width, value.translation.height) < Self.clickTolerance {
          panel.toggle()
        } else {
          model.placeCamera(change(model.cameraPlacement, value.translation))
        }
        draggedPlacement = nil
      }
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
            panel.toggle()
          }
        }
        clickStart = nil
      }
  }
}

extension CameraPlacement.Corner {
  fileprivate var alignment: Alignment {
    switch self {
    case .topLeading: .topLeading
    case .topTrailing: .topTrailing
    case .bottomLeading: .bottomLeading
    case .bottomTrailing: .bottomTrailing
    }
  }

  fileprivate var framePosition: FrameResizePosition {
    switch self {
    case .topLeading: .topLeading
    case .topTrailing: .topTrailing
    case .bottomLeading: .bottomLeading
    case .bottomTrailing: .bottomTrailing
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
    panel: PanelVisibility(pointerHideDelay: .seconds(3))
  )
}
