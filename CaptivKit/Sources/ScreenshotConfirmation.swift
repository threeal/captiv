import SwiftUI

/// A short note that a screenshot was saved, which fades away on its own.
///
/// Each new screenshot gives it a new identity, so it shows again for its full time.
struct ScreenshotConfirmation: View {
  @State private var isShown = true

  var body: some View {
    Group {
      if isShown {
        Text("Screenshot saved")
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
