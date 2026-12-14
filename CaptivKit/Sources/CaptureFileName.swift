import Foundation

/// The name, without its extension, of a recording or screenshot made at the given time, down to the millisecond, such
/// as "captiv-2026-12-13-21-04-11-482", so files made within the same second still get their own names.
public nonisolated func captureFileName(at date: Date) -> String {
  let formatter = DateFormatter()
  formatter.locale = Locale(identifier: "en_US_POSIX")
  formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
  return "captiv-\(formatter.string(from: date))"
}
