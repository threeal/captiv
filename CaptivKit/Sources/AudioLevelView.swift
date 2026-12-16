import SwiftUI

/// A small meter of an audio input's recent levels, drawn as white bars growing up and down from a center line, newest
/// on the right, each brighter the louder it is, sampling the next level through the given action as it shows.
struct AudioLevelView: View {
  let levels: [Double]
  let label: String
  let sample: () -> Void

  var body: some View {
    HStack(spacing: 1) {
      ForEach(levels.indices, id: \.self) { index in
        Capsule()
          .fill(.white.opacity(0.4 + 0.6 * levels[index]))
          .frame(width: 2, height: max(2, 16 * levels[index]))
      }
    }
    .frame(height: 16)
    .accessibilityElement()
    .accessibilityLabel(label)
    .task {
      while !Task.isCancelled {
        sample()
        try? await Task.sleep(for: .milliseconds(50))
      }
    }
  }
}

/// An ``AudioLevelView`` in a small dark badge over the picture, after an icon telling whose level it is.
struct AudioLevelBadge: View {
  let systemImage: String
  let levels: [Double]
  let label: String
  let sample: () -> Void

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: systemImage)
        .frame(width: 16)
      AudioLevelView(levels: levels, label: label, sample: sample)
    }
    .overlayBadge()
  }
}
