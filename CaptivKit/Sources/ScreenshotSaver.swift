/// Saves the video input's current frame as a picture.
public protocol ScreenshotSaver {
  /// Saves the frame being shown now into a new file, telling whether it was saved.
  func saveScreenshot() async -> Bool
}

/// Saves nothing, reporting each screenshot as saved.
public struct InertScreenshotSaver: ScreenshotSaver {
  public init() {}

  public func saveScreenshot() async -> Bool {
    true
  }
}
