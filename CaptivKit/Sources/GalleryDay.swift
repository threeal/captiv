import Foundation

/// The items a gallery shows for one day, under a heading naming that day.
public struct GalleryDay<Item: Identifiable>: Identifiable {
  /// When the day starts.
  public let id: Date

  /// "Today", "Yesterday", or the day's date.
  public let title: String

  /// The day's items, in the order they were given.
  public fileprivate(set) var items: [Item]

  /// The given items, newest first, grouped by the day each was made at, as the given calendar tells it in its time
  /// zone, and named in its locale relative to the given time.
  public static func days(
    of items: [Item], madeAt date: (Item) -> Date, now: Date, calendar: Calendar
  ) -> [GalleryDay] {
    let today = calendar.startOfDay(for: now)
    var days: [GalleryDay] = []
    for item in items {
      let start = calendar.startOfDay(for: date(item))
      if days.last?.id == start {
        days[days.count - 1].items.append(item)
      } else {
        days.append(
          GalleryDay(
            id: start, title: title(of: start, today: today, calendar: calendar), items: [item]))
      }
    }
    return days
  }

  private static func title(of start: Date, today: Date, calendar: Calendar) -> String {
    if start == today {
      return "Today"
    }
    if calendar.date(byAdding: .day, value: 1, to: start) == today {
      return "Yesterday"
    }
    var style = Date.FormatStyle(
      date: .long, time: .omitted, calendar: calendar, timeZone: calendar.timeZone)
    if let locale = calendar.locale {
      style.locale = locale
    }
    return start.formatted(style)
  }
}
