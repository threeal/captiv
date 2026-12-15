import SwiftUI

/// Lays out two views across the top of the window: the first in the middle and the second at the trailing edge.
///
/// When the first in the middle would overlap the second, it moves beside the second instead, and when even that
/// doesn't fit, it moves above the second, both at the trailing edge.
struct TopBarLayout: Layout {
  /// Where each view goes, from the top leading corner of the given width.
  struct Frames: Equatable {
    var middle: CGRect
    var trailing: CGRect
  }

  static let spacing: CGFloat = 8

  static func frames(middle: CGSize, trailing: CGSize, width: CGFloat) -> Frames {
    let trailingFrame = CGRect(origin: CGPoint(x: width - trailing.width, y: 0), size: trailing)
    if middle.width / 2 + spacing + trailing.width <= width / 2 {
      return Frames(
        middle: CGRect(origin: CGPoint(x: (width - middle.width) / 2, y: 0), size: middle),
        trailing: trailingFrame)
    }
    if middle.width + spacing + trailing.width <= width {
      return Frames(
        middle: CGRect(
          origin: CGPoint(x: trailingFrame.minX - spacing - middle.width, y: 0), size: middle),
        trailing: trailingFrame)
    }
    return Frames(
      middle: CGRect(origin: CGPoint(x: width - middle.width, y: 0), size: middle),
      trailing: trailingFrame.offsetBy(dx: 0, dy: middle.height + spacing))
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.replacingUnspecifiedDimensions().width
    let frames = frames(width: width, subviews: subviews)
    return CGSize(width: width, height: frames.middle.union(frames.trailing).maxY)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let frames = frames(width: bounds.width, subviews: subviews)
    for (subview, frame) in zip(subviews, [frames.middle, frames.trailing]) {
      subview.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
        proposal: ProposedViewSize(frame.size))
    }
  }

  /// Where the middle and trailing views go, which are always the only two given.
  private func frames(width: CGFloat, subviews: Subviews) -> Frames {
    Self.frames(
      middle: subviews[0].sizeThatFits(.unspecified),
      trailing: subviews[1].sizeThatFits(.unspecified), width: width)
  }
}
