import SwiftUI

/// The page showing the recordings as a grid of thumbnails under a heading for each day, newest first, each with when
/// it started and how long it runs. Clicking one plays it in Captiv, and its context menu deletes it after asking.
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
        GalleryGrid(
          days: library.days(), scroll: Bindable(library).scroll, open: library.play
        ) { recording in
          RecordingThumbnail(library: library, recording: recording)
        } menu: { recording in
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

/// A recording's thumbnail, with when it started under it. Once its movies are read, it looks like a still of the
/// recording as it plays: the console's picture, with the player's camera in its box where it was, each only when its
/// movie has a picture. Badges over its top corners, clear of where the camera usually sits, tell which movies have
/// sound and how long it runs.
private struct RecordingThumbnail: View {
  let library: RecordingLibrary
  let recording: Recording

  @State private var preview: RecordingPreview?

  var body: some View {
    GalleryTile(image: preview?.console?.frame, time: recording.info.startedAt, size: preview?.size)
    {
      if let preview, let length = preview.length {
        if let camera = preview.player?.frame {
          GeometryReader { geometry in
            let box = preview.cameraFrame(of: camera, in: geometry.size)
            Image(decorative: camera, scale: 1)
              .resizable()
              .scaledToFill()
              .scaleEffect(x: preview.camera.mirrored ? -1 : 1)
              .frame(width: box.width, height: box.height)
              .clipShape(.rect(cornerRadius: 3))
              .position(x: box.midX, y: box.midY)
          }
        }
        HStack(spacing: 4) {
          if preview.console?.hasSound == true {
            badge(Image(systemName: "speaker.wave.2.fill").accessibilityLabel("Console sound"))
          }
          if preview.player?.hasSound == true {
            badge(Image(systemName: "mic.fill").accessibilityLabel("Microphone sound"))
          }
          Spacer()
          badge(Text(minutesAndSeconds(length)).monospacedDigit())
        }
        .font(.caption)
        .padding(6)
        .frame(maxHeight: .infinity, alignment: .top)
      }
    }
    .task(id: recording.id) { preview = await library.preview(of: recording.id) }
  }

  /// The given content in a dark capsule, readable over any picture.
  private func badge(_ content: some View) -> some View {
    content
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background(.black.opacity(0.6), in: .capsule)
      .foregroundStyle(.white)
  }
}
