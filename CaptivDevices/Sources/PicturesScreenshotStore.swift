import CaptivKit
import Foundation
import ImageIO

/// Finds the screenshots in their folder in the Pictures folder, loads their pictures away from the main thread, and deletes them.
public struct PicturesScreenshotStore: ScreenshotStore {
  public init() {}

  public func fileNames() -> [String] {
    (try? FileManager.default.contentsOfDirectory(
      atPath: userFileURL(in: "Pictures", named: screenshotsFolder).path))
      ?? []
  }

  /// Decodes the picture straight at the thumbnail's size, without decoding it at its full size first.
  @concurrent public func thumbnail(of name: String, maxPixelSize: Int) async -> CGImage? {
    guard let source = Self.imageSource(of: name) else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }

  /// Decodes the picture at its full size before returning it, so drawing it doesn't decode it on the main thread.
  @concurrent public func image(of name: String) async -> CGImage? {
    guard let source = Self.imageSource(of: name) else { return nil }
    let options: [CFString: Any] = [kCGImageSourceShouldCacheImmediately: true]
    return CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary)
  }

  public func delete(_ name: String) {
    try? FileManager.default.removeItem(at: Self.fileURL(name))
  }

  private nonisolated static func imageSource(of name: String) -> CGImageSource? {
    CGImageSourceCreateWithURL(fileURL(name) as CFURL, nil)
  }

  /// The file with the given name in the screenshots' folder.
  private nonisolated static func fileURL(_ name: String) -> URL {
    userFileURL(in: "Pictures", named: "\(screenshotsFolder)/\(name)")
  }
}
