import SwiftUI

/// A small meter of the playing audio input's recent levels, drawn as bars growing up and down from a center line, newest on the right.
struct AudioLevelView: View {
  let model: CaptureModel

  var body: some View {
    HStack(spacing: 1) {
      ForEach(model.levels.indices, id: \.self) { index in
        Capsule()
          .frame(width: 2, height: max(2, 16 * model.levels[index]))
      }
    }
    .frame(height: 16)
    .foregroundStyle(.tint)
    .accessibilityElement()
    .accessibilityLabel("Audio level")
    .task {
      while !Task.isCancelled {
        model.sampleLevel()
        try? await Task.sleep(for: .milliseconds(50))
      }
    }
  }
}
