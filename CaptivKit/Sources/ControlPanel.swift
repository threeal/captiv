import SwiftUI

/// The floating panel over the viewer, holding the play/stop button, then the video input's picker and mode picker,
/// then the audio input's picker and level meter, for each kind that can play.
///
/// It lays them out in one row when the window is wide enough, or puts the audio controls in a second row otherwise.
struct ControlPanel: View {
  let model: CaptureModel

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 16) {
        playButton
        videoControls
        audioControls
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 10)
      .glassEffect(in: .capsule)

      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 16) {
          playButton
          videoControls
        }
        audioControls
      }
      .padding(16)
      .glassEffect(in: .rect(cornerRadius: 24))
    }
  }

  private var playButton: some View {
    Group {
      if model.isPlaying {
        Button("Stop", systemImage: "stop.fill") { model.setPlaying(false) }
      } else {
        Button("Play", systemImage: "play.fill") { model.setPlaying(true) }
      }
    }
    .labelStyle(.iconOnly)
  }

  @ViewBuilder private var videoControls: some View {
    if model.canPlayVideo {
      HStack(spacing: 6) {
        InputPicker(title: "Video input", systemImage: "video.fill", selection: model.video)
        if model.video.availableID != nil {
          VideoModePicker(model: model)
        }
      }
    }
  }

  @ViewBuilder private var audioControls: some View {
    if model.canPlayAudio {
      HStack(spacing: 12) {
        InputPicker(title: "Audio input", systemImage: "mic.fill", selection: model.audio)
        AudioLevelView(model: model)
      }
    }
  }
}

/// A compact picker of one kind of input, or none, after a symbol of its kind, so pickers showing the same device name,
/// such as a capture card's video and audio, can be told apart. The picker is labeled only for VoiceOver.
///
/// While the selected input is disconnected, it stays listed last as a disabled entry, showing which one it waits for.
private struct InputPicker: View {
  let title: String
  let systemImage: String
  let selection: InputSelection

  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: systemImage)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
      picker
    }
  }

  private var picker: some View {
    Picker(title, selection: Binding(get: { selection.selectedID }, set: { selection.select($0) }))
    {
      Text("None").tag(String?.none)
      Divider()
      ForEach(selection.pickableInputs) { input in
        Text(input.name)
          .tag(Optional(input.id))
          .selectionDisabled(input.id == selection.missingInput?.id)
      }
    }
    .labelsHidden()
    .fixedSize()
  }
}

/// A compact picker of the selected video input's modes, with a divider before each new encoding or resolution,
/// labeled only for VoiceOver.
private struct VideoModePicker: View {
  let model: CaptureModel

  var body: some View {
    Picker(
      "Video mode",
      selection: Binding(get: { model.selectedVideoModeID }, set: { model.selectVideoMode($0) })
    ) {
      ForEach(Array(model.videoModes.enumerated()), id: \.element.id) { index, mode in
        if index > 0 && !mode.hasSameFormat(as: model.videoModes[index - 1]) {
          Divider()
        }
        Text(mode.name).tag(Optional(mode.id))
      }
    }
    .labelsHidden()
    .fixedSize()
  }
}
