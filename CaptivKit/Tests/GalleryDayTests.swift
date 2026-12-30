import Foundation
import Testing

@testable import CaptivKit

private struct Item: Identifiable {
  let id: String
  let madeAt: Date
}

/// A Gregorian calendar in the given time zone, naming days in American English.
private func calendar(_ timeZone: String) throws -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: timeZone))
  calendar.locale = Locale(identifier: "en_US")
  return calendar
}

/// The given time of December 2026 in UTC.
private func december(_ day: Int, _ hour: Int) throws -> Date {
  try #require(
    calendar("UTC").date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)))
}

@Test func itemsAreGroupedByTheDayTheyWereMadeAndNamedRelativeToToday() throws {
  let items = [
    Item(id: "a", madeAt: try december(13, 9)), Item(id: "b", madeAt: try december(13, 1)),
    Item(id: "c", madeAt: try december(12, 23)), Item(id: "d", madeAt: try december(10, 12)),
  ]
  let days = GalleryDay.days(
    of: items, madeAt: \.madeAt, now: try december(13, 10), calendar: try calendar("UTC"))
  #expect(days.map(\.title) == ["Today", "Yesterday", "December 10, 2026"])
  #expect(days.map { $0.items.map(\.id) } == [["a", "b"], ["c"], ["d"]])
  #expect(days.map(\.id) == [try december(13, 0), try december(12, 0), try december(10, 0)])
}

@Test func daysFollowTheCalendarsTimeZone() throws {
  let items = [
    Item(id: "a", madeAt: try december(12, 23)), Item(id: "b", madeAt: try december(12, 16)),
  ]
  let days = GalleryDay.days(
    of: items, madeAt: \.madeAt, now: try december(13, 10), calendar: try calendar("Asia/Jakarta"))
  #expect(days.map(\.title) == ["Today", "Yesterday"])
}
