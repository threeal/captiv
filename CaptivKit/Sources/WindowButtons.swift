import AppKit
import SwiftUI

extension View {
  /// Hides the window's close, minimize and zoom buttons while the given condition holds.
  func windowButtonsHidden(_ hidden: Bool) -> some View {
    background(WindowButtons(hidden: hidden))
  }
}

/// Shows or hides the buttons of the window it's in, as it's updated.
private struct WindowButtons: NSViewRepresentable {
  let hidden: Bool

  func makeNSView(context: Context) -> NSView {
    NSView()
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
      nsView.window?.standardWindowButton(button)?.isHidden = hidden
    }
  }
}
