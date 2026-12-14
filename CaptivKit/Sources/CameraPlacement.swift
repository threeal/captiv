import CoreGraphics

/// Where the camera preview sits on the picture, kept as shares of the picture rather than points, so it keeps its place
/// and relative size as the window, the picture, or the camera changes shape.
///
/// Its width is a share of the picture's width, and its position a share of the room left around it, from 0 for the
/// left or top edge to 1 for the right or bottom one, so it always stays inside the picture. It shrinks only when it
/// would otherwise not fit, and keeps a margin from the picture's edges.
public struct CameraPlacement: Equatable {
  /// A corner of the preview, dragged to resize it while the opposite corner stays put.
  public enum Corner: CaseIterable {
    case topLeading, topTrailing, bottomLeading, bottomTrailing

    var isTrailing: Bool {
      self == .topTrailing || self == .bottomTrailing
    }

    var isBottom: Bool {
      self == .bottomLeading || self == .bottomTrailing
    }
  }

  /// At the bottom right, a quarter of the picture's width.
  public static let standard = CameraPlacement(x: 1, y: 1, width: 0.25)

  /// The smallest share of the picture's width the preview can take.
  static let minimumWidth = 0.1

  /// How far, in points, the preview stays from the picture's edges.
  static let margin = 16.0

  public let x: Double
  public let y: Double
  public let width: Double

  /// A placement with the given shares, each kept within what a placement can take.
  public init(x: Double, y: Double, width: Double) {
    self.x = min(max(x, 0), 1)
    self.y = min(max(y, 0), 1)
    self.width = min(max(width, Self.minimumWidth), 1)
  }

  /// The placement of the given frame within the given area, keeping the frame inside it.
  private init(frame: CGRect, in area: CGRect) {
    let roomX = area.width - frame.width
    let roomY = area.height - frame.height
    self.init(
      x: roomX > 0 ? (frame.minX - area.minX) / roomX : 1,
      y: roomY > 0 ? (frame.minY - area.minY) / roomY : 1,
      width: area.width > 0 ? frame.width / area.width : Self.minimumWidth
    )
  }

  /// Where the picture shows in a view of the given size: as large as fits in its shape, centered, or the whole view
  /// when its shape isn't known.
  public static func pictureFrame(aspectRatio: Double?, in size: CGSize) -> CGRect {
    guard let aspectRatio else { return CGRect(origin: .zero, size: size) }
    let width = min(size.width, size.height * aspectRatio)
    let height = width / aspectRatio
    return CGRect(
      x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
  }

  /// Where the preview shows on the given picture, in the given shape.
  public func frame(in picture: CGRect, aspectRatio: Double) -> CGRect {
    let area = Self.area(in: picture)
    let width = min(self.width * area.width, area.height * aspectRatio)
    let height = width / aspectRatio
    return CGRect(
      x: area.minX + x * (area.width - width),
      y: area.minY + y * (area.height - height),
      width: width,
      height: height
    )
  }

  /// The placement after dragging the preview by the given distance, stopping at the picture's edges.
  public func moved(by translation: CGSize, in picture: CGRect, aspectRatio: Double)
    -> CameraPlacement
  {
    let frame = frame(in: picture, aspectRatio: aspectRatio)
    return CameraPlacement(
      frame: frame.offsetBy(dx: translation.width, dy: translation.height),
      in: Self.area(in: picture))
  }

  /// The placement after dragging the given corner by the given distance, keeping the shape and the opposite corner,
  /// growing no further than the picture's edges and shrinking no smaller than the minimum.
  ///
  /// It follows whichever way the corner moved more, across or down.
  public func resized(
    dragging corner: Corner, by translation: CGSize, in picture: CGRect, aspectRatio: Double
  ) -> CameraPlacement {
    let area = Self.area(in: picture)
    let frame = frame(in: picture, aspectRatio: aspectRatio)
    let dx = corner.isTrailing ? translation.width : -translation.width
    let dy = (corner.isBottom ? translation.height : -translation.height) * aspectRatio
    let roomX = corner.isTrailing ? area.maxX - frame.minX : frame.maxX - area.minX
    let roomY = corner.isBottom ? area.maxY - frame.minY : frame.maxY - area.minY
    let width = max(
      min(frame.width + (abs(dx) >= abs(dy) ? dx : dy), roomX, roomY * aspectRatio),
      Self.minimumWidth * area.width)
    let height = width / aspectRatio
    return CameraPlacement(
      frame: CGRect(
        x: corner.isTrailing ? frame.minX : frame.maxX - width,
        y: corner.isBottom ? frame.minY : frame.maxY - height,
        width: width,
        height: height
      ),
      in: area
    )
  }

  /// The part of the picture the preview can take, inside the margin.
  private static func area(in picture: CGRect) -> CGRect {
    CGRect(
      x: picture.minX + margin,
      y: picture.minY + margin,
      width: max(picture.width - margin * 2, 0),
      height: max(picture.height - margin * 2, 0)
    )
  }
}
