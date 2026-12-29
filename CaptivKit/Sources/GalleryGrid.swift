import SwiftUI

/// A grid of thumbnails, each opening its item when clicked and offering the item's actions in its context menu.
struct GalleryGrid<Item: Identifiable, Tile: View, Menu: View>: View where Item.ID == String {
  let items: [Item]
  let open: (Item.ID) -> Void
  @ViewBuilder let tile: (Item) -> Tile
  @ViewBuilder let menu: (Item) -> Menu

  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 160, maximum: 240), spacing: 16)]) {
        ForEach(items) { item in
          Button {
            open(item.id)
          } label: {
            tile(item)
          }
          .buttonStyle(.plain)
          .contextMenu { menu(item) }
          .accessibilityIdentifier(item.id)
        }
      }
      .padding()
    }
  }
}

/// A thumbnail in its own box, with what's given drawn over it and the given time under it.
struct GalleryTile<Overlay: View>: View {
  let image: CGImage?
  let time: Date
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
      Text(time, format: .dateTime.month().day().hour().minute().second())
        .font(.caption)
        .foregroundStyle(.secondary)
    }
    .contentShape(.rect)
  }
}

extension GalleryTile where Overlay == EmptyView {
  init(image: CGImage?, time: Date) {
    self.init(image: image, time: time, overlay: EmptyView.init)
  }
}
