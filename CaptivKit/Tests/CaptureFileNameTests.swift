import Foundation
import Testing

@testable import CaptivKit

@Test func captureTimestampIsTimeDownToMillisecond() throws {
  let components = DateComponents(
    calendar: Calendar(identifier: .gregorian), timeZone: .current,
    year: 2026, month: 12, day: 13, hour: 21, minute: 4, second: 11, nanosecond: 482_000_000)
  let date = try #require(components.date)
  #expect(captureTimestamp(at: date) == "2026-12-13-21-04-11-482")
  #expect(captureFileName(at: date) == "captiv-2026-12-13-21-04-11-482")
}
