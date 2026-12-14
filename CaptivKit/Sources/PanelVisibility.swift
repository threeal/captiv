import Observation

/// Whether the settings panel shows over the picture, which changes only when asked, and when the pointer should hide
/// while the panel is hidden.
///
/// The panel starts shown.
@Observable
public final class PanelVisibility {
  public private(set) var isVisible = true

  /// How many times the pointer should have hidden, after staying still for the delay while the panel was hidden.
  /// It only grows, so each hide can be acted on as it happens.
  public private(set) var pointerHides = 0

  /// The task hiding the pointer once the delay passes, if one is waiting.
  @ObservationIgnored private(set) var pendingPointerHide: Task<Void, Never>?

  private let pointerHideDelay: Duration

  public init(pointerHideDelay: Duration) {
    self.pointerHideDelay = pointerHideDelay
  }

  /// Shows the panel.
  public func show() {
    isVisible = true
    stopPointerHide()
  }

  /// Hides the panel.
  public func hide() {
    isVisible = false
  }

  /// Hides the panel while it shows, or shows it while it's hidden.
  public func toggle() {
    if isVisible {
      hide()
    } else {
      show()
    }
  }

  /// Starts the delay over for hiding the pointer, which runs only while the panel is hidden.
  public func pointerMoved() {
    stopPointerHide()
    guard !isVisible else { return }
    pendingPointerHide = Task { [weak self, pointerHideDelay] in
      try? await Task.sleep(for: pointerHideDelay)
      guard !Task.isCancelled else { return }
      self?.pointerHides += 1
    }
  }

  /// Stops any delay for hiding the pointer, such as when it leaves the window.
  public func pointerLeft() {
    stopPointerHide()
  }

  private func stopPointerHide() {
    pendingPointerHide?.cancel()
    pendingPointerHide = nil
  }
}
