import CaptivKit
import Foundation

/// Keeps the Mac awake by holding a `ProcessInfo` activity that disables idle display sleep.
public final class ActivitySleepBlocker: SleepBlocker {
  private var activity: (any NSObjectProtocol)?

  public init() {}

  public func setBlocking(_ blocking: Bool) {
    if blocking {
      if activity == nil {
        activity = ProcessInfo.processInfo.beginActivity(
          options: .idleDisplaySleepDisabled,
          reason: "Playing a capture input"
        )
      }
    } else if let activity {
      ProcessInfo.processInfo.endActivity(activity)
      self.activity = nil
    }
  }
}
