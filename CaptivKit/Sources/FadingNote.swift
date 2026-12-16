import SwiftUI

/// A short note in a badge over the picture, such as that a screenshot was saved, which fades away on its own.
///
/// Giving it a new identity each time it's noted shows it again for its full time.
struct FadingNote: View {
  let text: String

  @State private var isShown = true

  var body: some View {
    Group {
      if isShown {
        Text(text)
          .overlayBadge()
          .transition(.opacity)
      }
    }
    .animation(.easeInOut(duration: 0.25), value: isShown)
    .task {
      try? await Task.sleep(for: .seconds(1.5))
      isShown = false
    }
  }
}
