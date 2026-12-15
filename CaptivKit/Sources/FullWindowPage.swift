import AppKit
import SwiftUI

/// A page filling the window with a picture, such as the live monitor, with controls over it that stay out of the way.
///
/// The controls show once the pointer moves, and hide along with it once it stays still. A click on the picture that
/// doesn't drag it, or Esc, shows or hides them at once. They hold a button going back to the page this one was opened
/// from, along with whatever controls the page adds. Dragging the picture moves the window.
struct FullWindowPage<Picture: View, Overlay: View>: View {
  let controls: ControlsVisibility

  /// The name of the page the back button goes to.
  let backTitle: String

  let back: () -> Void

  @ViewBuilder let picture: Picture

  /// What the page shows over its picture, under the back button, which hides or shows on its own.
  @ViewBuilder let overlay: Overlay

  /// Where the mouse was pressed on the picture, in screen coordinates, while it's held.
  @State private var clickStart: NSPoint?

  /// Where the pointer was last seen over the page, to tell when it really moves, since the page also hears of it
  /// staying put, such as whenever what's under it changes.
  @State private var pointerLocation: CGPoint?

  var body: some View {
    ZStack {
      Color.black
      picture
      Color.clear
        .contentShape(.rect)
        .gesture(WindowDragGesture())
        .simultaneousGesture(clickGesture)
      overlay
      if controls.isVisible {
        Button(action: back) {
          Label(backTitle, systemImage: "chevron.backward")
        }
        .buttonStyle(.plain)
        .overlayBadge()
        .accessibilityIdentifier("Back")
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 16)
        .transition(.opacity)
      }
    }
    .ignoresSafeArea()
    .animation(.easeInOut(duration: 0.25), value: controls.isVisible)
    .background {
      Button("Toggle Controls", action: controls.toggle)
        .keyboardShortcut(.escape, modifiers: [])
        .opacity(0)
        .accessibilityHidden(true)
    }
    .onContinuousHover { phase in
      switch phase {
      case .active(let location):
        guard location != pointerLocation else { return }
        pointerLocation = location
        clickStart = nil
        controls.show()
      case .ended:
        pointerLocation = nil
        controls.pointerLeft()
      }
    }
    .onChange(of: controls.pointerHides) {
      NSCursor.setHiddenUntilMouseMoves(true)
    }
    .onAppear(perform: controls.show)
    .toolbar(removing: .title)
    .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    .environment(\.colorScheme, .dark)
  }

  /// Shows or hides the controls when the mouse is pressed and released on the picture without moving, measured on
  /// screen since dragging the window keeps the mouse still within it.
  private var clickGesture: some Gesture {
    DragGesture(minimumDistance: 0)
      .onChanged { _ in
        if clickStart == nil {
          clickStart = NSEvent.mouseLocation
        }
      }
      .onEnded { _ in
        if let clickStart {
          let end = NSEvent.mouseLocation
          if hypot(end.x - clickStart.x, end.y - clickStart.y) < ControlsVisibility.clickTolerance {
            controls.toggle()
          }
        }
        clickStart = nil
      }
  }
}
