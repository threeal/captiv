import Foundation

/// The given time down to the millisecond, such as "2026-12-13-21-04-11-482", so captures made within the same second
/// still get their own names.
public nonisolated func captureTimestamp(at date: Date) -> String {
  timestampFormatter().string(from: date)
}

/// The name, without its extension, of a screenshot made at the given time, such as "captiv-2026-12-13-21-04-11-482".
public nonisolated func captureFileName(at date: Date) -> String {
  "captiv-\(captureTimestamp(at: date))"
}

/// The time a timestamp from ``captureTimestamp(at:)`` stands for, or nil when the text isn't one.
public nonisolated func captureDate(fromTimestamp timestamp: String) -> Date? {
  timestampFormatter().date(from: timestamp)
}

private nonisolated func timestampFormatter() -> DateFormatter {
  let formatter = DateFormatter()
  formatter.locale = Locale(identifier: "en_US_POSIX")
  formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
  return formatter
}
