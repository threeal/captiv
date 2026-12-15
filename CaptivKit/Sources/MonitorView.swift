import SwiftUI

/// The live picture filling the window, with the selected camera in a small preview on it, on a ``FullWindowPage``
/// going back to the settings, which asks first while recording.
///
/// While there's no picture, a note in the middle says why: no video input selected, it's disconnected, or camera
/// access isn't allowed. The recording indicator and short notes on what the keys did, such as that a screenshot was
/// saved or that there was nothing to record, show at the top, along with the audio levels, or that their access isn't
/// allowed, while the controls show or while recording.
/// The camera preview moves by dragging it, and resizes by dragging its corners while the controls show.
/// Pressing R starts or stops recording, and pressing S saves a screenshot.
struct MonitorView: View {
  /// How large, in points, each corner of the camera preview that resizes it is.
  private static let cornerSize = 20.0

  let model: CaptureModel
  let controls: ControlsVisibility

  /// Where the camera preview is being dragged to, while the mouse is held on it.
  @State private var draggedPlacement: CameraPlacement?

  /// Whether leaving is waiting on the recording being stopped.
  @State private var confirmingLeave = false

  var body: some View {
    FullWindowPage(controls: controls, backTitle: "Settings", back: leave) {
      VideoPreviewView(preview: model.preview)
    } overlay: {
      videoStatus
      if model.isShowingCamera {
        cameraPreview
      }
      // The levels keep clear of the window's buttons at the top leading corner.
      TopBarLayout {
        VStack(spacing: TopBarLayout.spacing) {
          if let start = model.recordingStart {
            RecordingIndicator(model: model, start: start)
          }
          if let notice = model.notice {
            FadingNote(text: notice.text)
              .id(model.noticeCount)
          }
        }
        HStack(spacing: TopBarLayout.spacing) {
          if controls.isVisible || model.isRecording {
            levels
          }
        }
      }
      .frame(maxHeight: .infinity, alignment: .top)
      .padding([.top, .horizontal], 12)
    }
    .background {
      Group {
        Button("Toggle Recording") { model.toggleRecording() }
          .keyboardShortcut("r", modifiers: [])
        Button("Save Screenshot") { Task { await model.saveScreenshot() } }
          .keyboardShortcut("s", modifiers: [])
      }
      .opacity(0)
      .accessibilityHidden(true)
    }
    .confirmationDialog("Stop recording?", isPresented: $confirmingLeave) {
      Button("Stop Recording", role: .destructive, action: model.stopMonitoring)
    } message: {
      Text("Going back to settings stops the recording.")
    }
  }

  /// Why there's no picture, in the middle of the window, while there's none to show.
  @ViewBuilder private var videoStatus: some View {
    if model.video.selectedID == nil {
      Label("No video input", systemImage: "video.slash.fill")
        .overlayBadge()
    } else if model.videoLacksAccess {
      Label("No camera access", systemImage: "video.slash.fill")
        .overlayBadge()
    } else if let input = model.video.missingInput {
      Label("\(input.name) is disconnected", systemImage: "cable.connector.slash")
        .overlayBadge()
    }
  }

  /// The levels of the console's audio and the player's microphone, each while it plays, or a note in their place
  /// while either is selected without microphone access.
  @ViewBuilder private var levels: some View {
    if model.audioLacksAccess || model.microphoneLacksAccess {
      Label("No microphone access", systemImage: "mic.slash.fill")
        .overlayBadge()
    }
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

  /// Stops monitoring, or asks first while recording, since that stops the recording too.
  private func leave() {
    if model.isRecording {
      confirmingLeave = true
    } else {
      model.stopMonitoring()
    }
  }
}

extension MonitorView {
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
          // The corners only resize while the controls show, keeping them out of the way while playing.
          ForEach(controls.isVisible ? CameraPlacement.Corner.allCases : [], id: \.self) { corner in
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
  /// it by the whole drag once released, or shows or hides the controls when it's released without moving, like a click
  /// on the picture.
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
        if hypot(value.translation.width, value.translation.height)
          < ControlsVisibility.clickTolerance
        {
          controls.toggle()
        } else {
          model.placeCamera(change(model.cameraPlacement, value.translation))
        }
        draggedPlacement = nil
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
