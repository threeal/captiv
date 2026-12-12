import Observation

/// Whether the controls show over the picture: shown on activity, then hidden again once a delay passes without any,
/// unless the pointer is over them or one of their menus is open.
@Observable
public final class ControlsVisibility {
  public private(set) var isVisible = true

  /// The task hiding the controls once the delay passes, if one is waiting.
  @ObservationIgnored private(set) var pendingHide: Task<Void, Never>?

  @ObservationIgnored private var isPointerOverControls = false
  @ObservationIgnored private var isMenuOpen = false
  private let hideDelay: Duration

  public init(hideDelay: Duration) {
    self.hideDelay = hideDelay
  }

  /// Shows the controls, which hide again once the delay passes.
  public func show() {
    isVisible = true
    scheduleHide()
  }

  /// Hides the controls at once while they show, or shows them while they're hidden.
  public func toggle() {
    if isVisible {
      pendingHide?.cancel()
      pendingHide = nil
      isPointerOverControls = false
      isVisible = false
    } else {
      show()
    }
  }

  /// Keeps the controls shown while the pointer is over them, and lets them hide after the delay once it leaves.
  public func setPointerOverControls(_ isOver: Bool) {
    isPointerOverControls = isOver
    scheduleHide()
  }

  /// Keeps the controls shown while a menu is open, such as a picker's, and lets them hide after the delay once it closes.
  public func setMenuOpen(_ isOpen: Bool) {
    isMenuOpen = isOpen
    scheduleHide()
  }

  private func scheduleHide() {
    pendingHide?.cancel()
    pendingHide = nil
    guard isVisible && !isPointerOverControls && !isMenuOpen else { return }
    pendingHide = Task { [weak self, hideDelay] in
      try? await Task.sleep(for: hideDelay)
      guard !Task.isCancelled else { return }
      self?.isVisible = false
    }
  }
}
