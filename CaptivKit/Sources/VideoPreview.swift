import AppKit

/// Makes the view that shows the playing video input.
public protocol VideoPreview {
  /// A view showing the playing video input, or nothing while none plays, which may be the same one each time.
  func makeView() -> NSView
}

/// Shows nothing at all.
public struct BlankVideoPreview: VideoPreview {
  public init() {}

  public func makeView() -> NSView {
    NSView()
  }
}
