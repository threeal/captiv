import SwiftUI

extension View {
  /// Puts this view in a small dark capsule over the picture, all of the same height so they line up in a row.
  func overlayBadge() -> some View {
    frame(height: 28)
      .padding(.horizontal, 12)
      .background(.black.opacity(0.6), in: .capsule)
  }
}
