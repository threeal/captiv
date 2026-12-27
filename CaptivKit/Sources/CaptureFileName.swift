import Foundation

/// The given time down to the millisecond, such as "2026-12-13-21-04-11-482", so captures made within the same second
/// still get their own names.
public nonisolated func captureTimestamp(at date: Date) -> String {
  let formatter = DateFormatter()
  formatter.locale = Locale(identifier: "en_US_POSIX")
  formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
  return formatter.string(from: date)
}

/// The name, without its extension, of a screenshot made at the given time, such as "captiv-2026-12-13-21-04-11-482".
public nonisolated func captureFileName(at date: Date) -> String {
  "captiv-\(captureTimestamp(at: date))"
}
