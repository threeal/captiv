import SwiftUI

/// A screenshot filling the window at its full size, on a ``FullWindowPage`` going back to the thumbnails.
///
/// Its thumbnail shows while the full picture loads. The controls show when it was taken and a button deleting it after
/// asking at the top, and buttons stepping to the newer or older screenshot at the sides. The left and right arrow keys
/// also step between them, and the Delete key also deletes it.
struct ScreenshotView: View {
  /// A screenshot's full picture, once loaded.
  private struct LoadedImage {
    var id: Screenshot.ID
    var image: CGImage?
  }

  let library: ScreenshotLibrary
  let screenshot: Screenshot
  let controls: ControlsVisibility

  @State private var loaded: LoadedImage?

  var body: some View {
    FullWindowPage(controls: controls, backTitle: "Screenshots", back: library.closeViewer) {
      if let image = shownImage {
        Image(decorative: image, scale: 1)
          .resizable()
          .scaledToFit()
      }
    } overlay: {
      if controls.isVisible {
        // The delete button keeps clear of the window's buttons at the top leading corner.
        TopBarLayout {
          Text(screenshot.takenAt, format: .dateTime.year().month().day().hour().minute().second())
            .overlayBadge()
            .accessibilityIdentifier(screenshot.id)
          Button("Delete", systemImage: "trash", action: library.confirmDeletingViewed)
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .overlayBadge()
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding([.top, .horizontal], 12)
        .transition(.opacity)
        HStack {
          if library.previous != nil {
            stepButton("Previous", systemImage: "chevron.backward", action: library.showPrevious)
          }
          Spacer()
          if library.next != nil {
            stepButton("Next", systemImage: "chevron.forward", action: library.showNext)
          }
        }
        .padding(.horizontal, 16)
        .transition(.opacity)
      }
    }
    .background {
      Group {
        Button("Previous Screenshot", action: library.showPrevious)
          .keyboardShortcut(.leftArrow, modifiers: [])
        Button("Next Screenshot", action: library.showNext)
          .keyboardShortcut(.rightArrow, modifiers: [])
        Button("Delete Screenshot", action: library.confirmDeletingViewed)
          .keyboardShortcut(.delete, modifiers: [])
      }
      .opacity(0)
      .accessibilityHidden(true)
    }
    .screenshotDeletionAlert(library)
    .task(id: screenshot.id) {
      loaded = LoadedImage(id: screenshot.id, image: await library.image(of: screenshot.id))
    }
  }

  /// The screenshot's full picture once it's loaded, or its thumbnail until then.
  private var shownImage: CGImage? {
    if let loaded, loaded.id == screenshot.id {
      return loaded.image
    }
    return library.loadedThumbnail(of: screenshot.id)
  }

  private func stepButton(
    _ title: String, systemImage: String, action: @escaping () -> Void
  ) -> some View {
    Button(title, systemImage: systemImage, action: action)
      .labelStyle(.iconOnly)
      .buttonStyle(.plain)
      .overlayBadge()
  }
}
