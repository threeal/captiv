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
  let model: CaptureModel
  let controls: ControlsVisibility

  @State private var drag: CameraDrag

  init(model: CaptureModel, controls: ControlsVisibility) {
    self.model = model
    self.controls = controls
    _drag = State(initialValue: CameraDrag(place: model.placeCamera, controls: controls))
  }

  var body: some View {
    FullWindowPage(controls: controls, backTitle: "Settings", back: model.leaveMonitor) {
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
    .confirmationDialog("Stop recording?", isPresented: Bindable(model).isConfirmingLeave) {
      Button("Stop Recording", role: .destructive, action: model.stopMonitoring)
    } message: {
      Text("Going back to settings stops the recording.")
    }
  }

  /// Why there's no picture, in the middle of the window, while there's none to show.
  @ViewBuilder private var videoStatus: some View {
    if let status = model.videoStatus {
      Label(status.text, systemImage: status.systemImage)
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
}

extension MonitorView {
  /// The camera placed on the video input's picture, or on the whole window while that isn't showing.
  private var cameraPreview: some View {
    GeometryReader { proxy in
      PlacedCameraView(
        preview: model.cameraPreview, placement: model.cameraPlacement,
        picture: CameraPlacement.pictureFrame(aspectRatio: model.videoAspectRatio, in: proxy.size),
        aspectRatio: model.cameraAspectRatio, drag: drag, controls: controls)
    }
    .ignoresSafeArea()
  }
}
