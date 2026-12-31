import SwiftUI

/// A plain button showing only its icon, centered in a square box the whole of which takes a click, so a thin icon such
/// as a minus sign is as easy to click as any other.
struct IconButtonStyle: ButtonStyle {
  /// How wide and tall, in points, the box taking a click is.
  static let size = 24.0

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .labelStyle(.iconOnly)
      .frame(width: Self.size, height: Self.size)
      .contentShape(.rect)
      .opacity(configuration.isPressed ? 0.6 : 1)
  }
}

extension ButtonStyle where Self == IconButtonStyle {
  /// A plain button showing only its icon in a box easy to click.
  static var icon: IconButtonStyle {
    IconButtonStyle()
  }
}
