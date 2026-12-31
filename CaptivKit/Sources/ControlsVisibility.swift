import Observation
import SwiftUI

/// Whether the controls over a picture filling the window show.
///
/// They show when asked or once the pointer moves, until it stays still for the delay, and hide when asked or once it
/// leaves. Hiding them other than by leaving also hides the pointer. A click on the picture, a press and release of
/// the mouse without moving it, shows or hides them. While a control is held, such as a slider being dragged, they
/// stay showing however still the pointer stays, and the delay starts over once it's released. A press of the mouse
/// while they show starts the delay over, as moving the pointer does, so clicking their buttons without moving keeps
/// them showing.
///
/// The controls start hidden.
@Observable
public final class ControlsVisibility {
  /// How far, in points, the mouse may move between pressing and releasing for it to count as a click, showing or
  /// hiding the controls, rather than a drag.
  static let clickTolerance = 4.0

  public private(set) var isVisible = false

  /// How many times the pointer should have hidden along with the controls. It only grows, so each hide can be acted on
  /// as it happens.
  public private(set) var pointerHides = 0

  /// The task hiding the controls once the delay passes, if one is waiting.
  @ObservationIgnored private(set) var pendingHide: Task<Void, Never>?

  /// Where the pointer was last seen over the picture, to tell when it really moves, since the picture also hears of it
  /// staying put, such as whenever what's under it changes.
  @ObservationIgnored private var pointerLocation: CGPoint?

  /// Whether a control is held, keeping the controls showing.
  @ObservationIgnored private(set) var isHeld = false

  /// Where the mouse was pressed on the picture, in screen coordinates, while it's held.
  @ObservationIgnored private var pressLocation: CGPoint?

  private let hideDelay: Duration

  public init(hideDelay: Duration) {
    self.hideDelay = hideDelay
  }

  /// Shows the controls, and starts the delay over for hiding them unless a control is held.
  public func show() {
    stopPendingHide()
    if !isVisible {
      isVisible = true
    }
    guard !isHeld else { return }
    pendingHide = Task { [weak self, hideDelay] in
      try? await Task.sleep(for: hideDelay)
      guard !Task.isCancelled else { return }
      self?.hide()
    }
  }

  /// Starts the delay for hiding the controls over while they show, for a press of the mouse anywhere over them or the
  /// picture, leaving hidden ones for the click to show.
  public func pressed() {
    guard isVisible else { return }
    show()
  }

  /// Hides the controls and the pointer at once.
  public func hide() {
    stopPendingHide()
    isVisible = false
    pointerHides += 1
  }

  /// Keeps the controls showing while the given value says a control is held, and starts the delay over for hiding
  /// them once it's released.
  public func hold(_ isHeld: Bool) {
    self.isHeld = isHeld
    show()
  }

  /// Hides the controls while they show, or shows them while they're hidden.
  public func toggle() {
    if isVisible {
      hide()
    } else {
      show()
    }
  }

  /// Shows the controls as the pointer moves over the picture, or hides them once it leaves.
  public func hover(_ phase: HoverPhase) {
    switch phase {
    case .active(let location):
      pointerMoved(to: location)
    case .ended:
      pointerLeft()
    }
  }

  /// Shows the controls once the pointer moves to somewhere else on the picture, which also stops it from counting as
  /// a click.
  func pointerMoved(to location: CGPoint) {
    guard location != pointerLocation else { return }
    pointerLocation = location
    pressLocation = nil
    show()
  }

  /// Hides the controls at once, leaving the pointer, which is now elsewhere.
  public func pointerLeft() {
    stopPendingHide()
    pointerLocation = nil
    isVisible = false
  }

  /// Notes where the mouse is pressed on the picture, in screen coordinates, as it's held, keeping where it was first
  /// pressed.
  public func press(at location: CGPoint) {
    if pressLocation == nil {
      pressLocation = location
    }
  }

  /// Shows or hides the controls once the mouse is released where it was pressed, in screen coordinates, as a click,
  /// measured on screen since dragging the window keeps the mouse still within it.
  public func release(at location: CGPoint) {
    if let pressLocation,
      hypot(location.x - pressLocation.x, location.y - pressLocation.y) < Self.clickTolerance
    {
      toggle()
    }
    pressLocation = nil
  }

  private func stopPendingHide() {
    pendingHide?.cancel()
    pendingHide = nil
  }
}
