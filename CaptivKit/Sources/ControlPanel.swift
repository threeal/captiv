import SwiftUI

/// The floating panel over the viewer, holding the play/stop button, a picker for each kind of input that can play, and the audio level meter.
struct ControlPanel: View {
  let model: CaptureModel

  var body: some View {
    HStack(spacing: 12) {
      Group {
        if model.isPlaying {
          Button("Stop", systemImage: "stop.fill") { model.setPlaying(false) }
        } else {
          Button("Play", systemImage: "play.fill") { model.setPlaying(true) }
        }
      }
      .labelStyle(.iconOnly)
      if model.canPlayVideo {
        InputPicker(title: "Video input", selection: model.video)
      }
      if model.canPlayAudio {
        InputPicker(title: "Audio input", selection: model.audio)
        AudioLevelView(model: model)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 10)
    .glassEffect(in: .capsule)
  }
}

/// A compact picker of one kind of input, or none, labeled only for VoiceOver.
private struct InputPicker: View {
  let title: String
  let selection: InputSelection

  var body: some View {
    Picker(title, selection: Binding(get: { selection.selectedID }, set: { selection.select($0) }))
    {
      Text("None").tag(String?.none)
      Divider()
      ForEach(selection.inputs) { input in
        Text(input.name).tag(Optional(input.id))
      }
    }
    .labelsHidden()
    .fixedSize()
  }
}
