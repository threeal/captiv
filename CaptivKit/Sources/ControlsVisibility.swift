import Observation

/// Whether the controls over a picture filling the window show.
///
/// They show when asked or once the pointer moves, until it stays still for the delay, and hide when asked or once it
/// leaves. Hiding them other than by leaving also hides the pointer.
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

  private let hideDelay: Duration

  public init(hideDelay: Duration) {
    self.hideDelay = hideDelay
  }

  /// Shows the controls, and starts the delay over for hiding them.
  public func show() {
    stopPendingHide()
    if !isVisible {
      isVisible = true
    }
    pendingHide = Task { [weak self, hideDelay] in
      try? await Task.sleep(for: hideDelay)
      guard !Task.isCancelled else { return }
      self?.hide()
    }
  }

  /// Hides the controls and the pointer at once.
  public func hide() {
    stopPendingHide()
    isVisible = false
    pointerHides += 1
  }

  /// Hides the controls while they show, or shows them while they're hidden.
  public func toggle() {
    if isVisible {
      hide()
    } else {
      show()
    }
  }

  /// Hides the controls at once, leaving the pointer, which is now elsewhere.
  public func pointerLeft() {
    stopPendingHide()
    isVisible = false
  }

  private func stopPendingHide() {
    pendingHide?.cancel()
    pendingHide = nil
  }
}
