import AppKit

/// Makes the view that shows the playing video input.
public protocol VideoPreview {
  /// A new view showing the playing video input, or nothing while none plays.
  func makeView() -> NSView
}

/// Shows nothing at all.
public struct BlankVideoPreview: VideoPreview {
  public init() {}

  public func makeView() -> NSView {
    NSView()
  }
}
