import SwiftUI

/// The floating panel over the viewer, holding the play/stop button, the input picker, and the level meter.
struct ControlPanel: View {
  let audio: AudioModel

  var body: some View {
    HStack(spacing: 12) {
      Group {
        if audio.isPlaying {
          Button("Stop", systemImage: "stop.fill") { audio.setPlaying(false) }
        } else {
          Button("Play", systemImage: "play.fill") { audio.setPlaying(true) }
        }
      }
      .labelStyle(.iconOnly)
      Picker(
        "Audio input",
        selection: Binding(get: { audio.selectedInputID }, set: { audio.select($0) })
      ) {
        ForEach(audio.inputs) { input in
          Text(input.name).tag(Optional(input.id))
        }
      }
      .labelsHidden()
      .fixedSize()
      AudioLevelView(audio: audio)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 10)
    .glassEffect(in: .capsule)
  }
}
