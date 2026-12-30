import SwiftUI

/// The page showing the screenshots as a grid of thumbnails under a heading for each day, newest first, each with when
/// it was taken. Clicking one
/// views it filling the window, and its context menu deletes it after asking.
///
/// The screenshots are listed again each time the page shows, picking up any saved since, and each thumbnail loads only
/// once it scrolls into view.
struct ScreenshotsView: View {
  let library: ScreenshotLibrary

  var body: some View {
    Group {
      if library.screenshots.isEmpty {
        ContentUnavailableView(
          "No Screenshots", systemImage: "photo.on.rectangle",
          description: Text("Screenshots saved while monitoring show up here."))
      } else {
        GalleryGrid(
          days: library.days(), scroll: Bindable(library).scroll, open: library.view
        ) { screenshot in
          ScreenshotThumbnail(library: library, screenshot: screenshot)
        } menu: { screenshot in
          Button("Delete", systemImage: "trash", role: .destructive) {
            library.confirmDeleting(screenshot.id)
          }
        }
      }
    }
    .screenshotDeletionAlert(library)
    .task { library.refresh() }
  }
}

/// A screenshot's thumbnail, with when it was taken under it.
private struct ScreenshotThumbnail: View {
  let library: ScreenshotLibrary
  let screenshot: Screenshot

  @State private var image: CGImage?

  var body: some View {
    GalleryTile(image: image, time: screenshot.takenAt)
      .task(id: screenshot.id) { image = await library.thumbnail(of: screenshot.id) }
  }
}

extension View {
  /// Asks whether to delete the screenshot the library asks about, deleting it permanently once confirmed.
  func screenshotDeletionAlert(_ library: ScreenshotLibrary) -> some View {
    alert("Delete this screenshot?", isPresented: Bindable(library).isConfirmingDeletion) {
      Button("Delete", role: .destructive, action: library.deletePending)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("It's deleted permanently and can't be restored.")
    }
  }
}
