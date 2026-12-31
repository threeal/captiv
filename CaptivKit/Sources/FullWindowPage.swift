import AppKit
import SwiftUI

/// A page filling the window with a picture, such as the live monitor, with controls over it that stay out of the way.
///
/// The controls show once the pointer moves, and hide along with it once it stays still, which a press of the mouse
/// anywhere on the page puts off as moving does. A click on the picture that doesn't drag it, or Esc, shows or hides
/// them at once. They hold a button going back to the page this one was opened
/// from, along with whatever controls the page adds. Dragging the picture moves the window.
struct FullWindowPage<Picture: View, Overlay: View>: View {
  let controls: ControlsVisibility

  /// The name of the page the back button goes to.
  let backTitle: String

  let back: () -> Void

  @ViewBuilder let picture: Picture

  /// What the page shows over its picture, under the back button, which hides or shows on its own.
  @ViewBuilder let overlay: Overlay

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
    .simultaneousGesture(pressGesture)
    .ignoresSafeArea()
    .animation(.easeInOut(duration: 0.25), value: controls.isVisible)
    .background {
      Button("Toggle Controls", action: controls.toggle)
        .keyboardShortcut(.escape, modifiers: [])
        .opacity(0)
        .accessibilityHidden(true)
    }
    .onContinuousHover(perform: controls.hover)
    .onChange(of: controls.pointerHides) { NSCursor.setHiddenUntilMouseMoves(true) }
    .onAppear(perform: controls.show)
    .toolbar(removing: .title)
    .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    .environment(\.colorScheme, .dark)
  }

  /// Tells the controls whenever the mouse is pressed anywhere on the page, its controls included.
  private var pressGesture: some Gesture {
    DragGesture(minimumDistance: 0).onChanged { _ in controls.pressed() }
  }

  /// Tells the controls where the mouse is pressed and released on the picture, on screen, to show or hide them on a
  /// click.
  private var clickGesture: some Gesture {
    DragGesture(minimumDistance: 0)
      .onChanged { _ in controls.press(at: NSEvent.mouseLocation) }
      .onEnded { _ in controls.release(at: NSEvent.mouseLocation) }
  }
}
