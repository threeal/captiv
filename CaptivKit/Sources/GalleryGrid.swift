import SwiftUI

/// A grid of thumbnails under a heading for each day, each opening its item when clicked and offering the item's
/// actions in its context menu.
///
/// It keeps how far it's scrolled in the given ``GalleryScroll``, and scrolls back there when it shows again, so coming
/// back from viewing an item finds the grid where it was.
struct GalleryGrid<Item: Identifiable, Tile: View, Menu: View>: View where Item.ID == String {
  let days: [GalleryDay<Item>]
  @Binding var scroll: GalleryScroll
  let open: (Item.ID) -> Void
  @ViewBuilder let tile: (Item) -> Tile
  @ViewBuilder let menu: (Item) -> Menu

  @State private var position = ScrollPosition()

  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 160, maximum: 240), spacing: 16)]) {
        ForEach(days) { day in
          Section {
            ForEach(day.items) { item in
              Button {
                open(item.id)
              } label: {
                tile(item)
              }
              .buttonStyle(.plain)
              .contextMenu { menu(item) }
              .accessibilityIdentifier(item.id)
            }
          } header: {
            Text(day.title)
              .font(.headline)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(.top, 8)
          }
        }
      }
      .padding()
    }
    .scrollPosition($position)
    .onScrollGeometryChange(for: CGFloat.self, of: \.contentOffsetFromTop) {
      scroll.scrolled(to: $1)
    }
    .onAppear {
      position.scrollTo(y: scroll.offset)
      scroll.restore()
    }
    .onDisappear { scroll.leave() }
  }
}

/// A thumbnail in its own box, with what's given drawn over it and the given time of day under it, its date left to the
/// day's heading above, followed by the given size when there is one.
struct GalleryTile<Overlay: View>: View {
  let image: CGImage?
  let time: Date
  var size: Int64?
  @ViewBuilder let overlay: () -> Overlay

  var body: some View {
    VStack(spacing: 6) {
      Color.secondary.opacity(0.15)
        .aspectRatio(16 / 9, contentMode: .fit)
        .overlay {
          if let image {
            Image(decorative: image, scale: 1)
              .resizable()
              .scaledToFit()
          }
        }
        .overlay(content: overlay)
        .clipShape(.rect(cornerRadius: 6))
      Text(caption)
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .contentShape(.rect)
  }

  private var caption: String {
    let time = time.formatted(.dateTime.hour().minute().second())
    guard let size else { return time }
    return "\(time) · \(size.formatted(.byteCount(style: .file)))"
  }
}

extension GalleryTile where Overlay == EmptyView {
  init(image: CGImage?, time: Date) {
    self.init(image: image, time: time, overlay: EmptyView.init)
  }
}

extension ScrollGeometry {
  /// How far the content is scrolled from its top, which ``ScrollPosition`` scrolls to, unlike the content offset, which
  /// starts below the window's toolbar.
  fileprivate var contentOffsetFromTop: CGFloat {
    contentOffset.y + contentInsets.top
  }
}
