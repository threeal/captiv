import CoreGraphics

/// How far a gallery is scrolled, kept while its grid comes and goes, such as while one of its items is viewed, so the
/// grid scrolls back there when it shows again.
///
/// A grid reports where it is as soon as it appears, at the top, before it scrolls back. Only what it reports after
/// scrolling back is kept, so that report doesn't lose the kept offset.
public struct GalleryScroll {
  /// How far the gallery is scrolled, in points from its top.
  public private(set) var offset: CGFloat = 0

  /// Whether the grid showing now has scrolled back to the kept offset.
  private var isRestored = false

  public init() {}

  /// Keeps the given offset the grid reports, once it has scrolled back.
  public mutating func scrolled(to offset: CGFloat) {
    if isRestored {
      self.offset = offset
    }
  }

  /// Notes that the grid showing now has scrolled back to the kept offset.
  public mutating func restore() {
    isRestored = true
  }

  /// Notes that the grid is gone, so the next one has yet to scroll back.
  public mutating func leave() {
    isRestored = false
  }
}
