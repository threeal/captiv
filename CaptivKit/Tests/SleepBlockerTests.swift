import Testing

@testable import CaptivKit

@Test func inertSleepBlockerAcceptsAnyRequest() {
  let sleepBlocker = InertSleepBlocker()
  sleepBlocker.setBlocking(true)
  sleepBlocker.setBlocking(false)
}
