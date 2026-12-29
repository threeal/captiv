import CoreGraphics
import Foundation

/// The folder in the Pictures folder that holds the screenshots.
public nonisolated let screenshotsFolder = "Captiv"

/// The extension of each screenshot's file.
private nonisolated let screenshotFileExtension = ".png"

/// The path among the pictures of a screenshot taken at the given time, such as
/// "Captiv/2026-12-13-21-04-11-482.png".
public nonisolated func screenshotPath(at date: Date) -> String {
  "\(screenshotsFolder)/\(captureTimestamp(at: date))\(screenshotFileExtension)"
}

/// A screenshot Captiv saved, known by its file's name.
public struct Screenshot: Identifiable, Equatable {
  /// The name of its file.
  public let id: String

  /// When it was taken.
  public let takenAt: Date

  /// The screenshot in the file with the given name in the screenshots' folder, such as
  /// "2026-12-13-21-04-11-482.png", taken at the time the name holds, or nil when the file isn't named like one Captiv
  /// saves.
  public init?(fileName: String) {
    guard fileName.hasSuffix(screenshotFileExtension),
      let takenAt = captureDate(
        fromTimestamp: String(fileName.dropLast(screenshotFileExtension.count)))
    else { return nil }
    id = fileName
    self.takenAt = takenAt
  }
}

/// Finds the screenshots' files, loads their pictures, and deletes them.
public protocol ScreenshotStore {
  /// The names of the files in the screenshots' folder, screenshots or not, in no particular order.
  func fileNames() -> [String]

  /// The picture in the file with the given name, shrunk to fit the given number of pixels on its longer side, or nil
  /// when it can't be read.
  func thumbnail(of name: String, maxPixelSize: Int) async -> CGImage?

  /// The picture in the file with the given name at its full size, or nil when it can't be read.
  func image(of name: String) async -> CGImage?

  /// Deletes the file with the given name permanently.
  func delete(_ name: String)
}

/// A few screenshots that exist only in memory, each a plain picture of its own color, deleted from there.
public final class SampleScreenshots: ScreenshotStore {
  private var list = [
    "2026-12-13-21-05-30-120.png",
    "2026-12-13-21-02-14-907.png",
    "2026-12-12-20-41-52-336.png",
  ]

  public init() {}

  public func fileNames() -> [String] {
    list
  }

  public func thumbnail(of name: String, maxPixelSize: Int) async -> CGImage? {
    Self.picture(of: name)
  }

  public func image(of name: String) async -> CGImage? {
    Self.picture(of: name)
  }

  public func delete(_ name: String) {
    list.removeAll { $0 == name }
  }

  /// A small picture in a color picked from the given name, with a lighter box in its middle.
  private static func picture(of name: String) -> CGImage? {
    let width = 640
    let height = 360
    let hue = CGFloat(name.unicodeScalars.reduce(0) { $0 + Int($1.value) } * 47 % 360) / 360
    let context = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    context?.setFillColor(color(hue: hue, brightness: 0.45))
    context?.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context?.setFillColor(color(hue: hue, brightness: 0.8))
    context?.fill(CGRect(x: width / 4, y: height / 4, width: width / 2, height: height / 2))
    return context?.makeImage()
  }

  private static func color(hue: CGFloat, brightness: CGFloat) -> CGColor {
    CGColor(
      red: brightness * (0.5 + 0.5 * cos(hue * 2 * .pi)),
      green: brightness * (0.5 + 0.5 * cos((hue - 1.0 / 3) * 2 * .pi)),
      blue: brightness * (0.5 + 0.5 * cos((hue - 2.0 / 3) * 2 * .pi)), alpha: 1)
  }
}
