/// Keeps the Mac's display, and with it the Mac, from sleeping while idle.
public protocol SleepBlocker {
  /// Starts keeping the Mac awake when `blocking` is true, or lets it sleep again when false.
  func setBlocking(_ blocking: Bool)
}

/// Never keeps the Mac awake, whatever it's asked.
public struct InertSleepBlocker: SleepBlocker {
  public init() {}

  public func setBlocking(_ blocking: Bool) {}
}
