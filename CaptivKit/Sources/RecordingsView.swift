import SwiftUI

/// The page showing the recordings as a grid of thumbnails, newest first, each with when it started and how long it
/// runs. Clicking one plays it in Captiv, and its context menu opens its movies in other apps, shows it in Finder, or
/// deletes it after asking.
///
/// The recordings are listed again each time the page shows, picking up any made since, and each thumbnail loads only
/// once it scrolls into view.
struct RecordingsView: View {
  let library: RecordingLibrary

  var body: some View {
    Group {
      if library.recordings.isEmpty {
        ContentUnavailableView(
          "No Recordings", systemImage: "film.stack",
          description: Text("Recordings made while monitoring show up here."))
      } else {
        GalleryGrid(items: library.recordings, open: library.play) { recording in
          RecordingThumbnail(library: library, recording: recording)
        } menu: { recording in
          Button("Open", systemImage: "arrow.up.forward.app") { library.open(recording.id) }
          Button("Show in Finder", systemImage: "folder") { library.reveal(recording.id) }
          Divider()
          Button("Delete", systemImage: "trash", role: .destructive) {
            library.confirmDeleting(recording.id)
          }
        }
      }
    }
    .alert("Delete this recording?", isPresented: Bindable(library).isConfirmingDeletion) {
      Button("Delete", role: .destructive, action: library.deletePending)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Its movies are deleted permanently and can't be restored.")
    }
    .task { library.refresh() }
  }
}

/// A recording's thumbnail, with when it started under it, and once its movies are read, how long it runs over its
/// corner and a sound icon when it has no picture.
private struct RecordingThumbnail: View {
  let library: RecordingLibrary
  let recording: Recording

  @State private var preview: RecordingPreview?

  var body: some View {
    GalleryTile(image: preview?.frame, time: recording.info.startedAt) {
      if let preview, let length = preview.length {
        if preview.frame == nil {
          Image(systemName: "waveform")
            .font(.title)
            .foregroundStyle(.secondary)
        }
        Text(minutesAndSeconds(length))
          .font(.caption.monospacedDigit())
          .padding(.horizontal, 6)
          .padding(.vertical, 2)
          .background(.black.opacity(0.6), in: .capsule)
          .foregroundStyle(.white)
          .padding(6)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
      }
    }
    .task(id: recording.id) { preview = await library.preview(of: recording.id) }
  }
}
