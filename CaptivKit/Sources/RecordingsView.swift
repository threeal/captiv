import SwiftUI

/// The page listing the recordings, newest first, each by when it started and which movies it has, with the selected
/// one's actions in the toolbar: playing it in Captiv, opening its movies in other apps, showing it in Finder, and
/// deleting it after asking.
///
/// The recordings are listed again each time the page shows, picking up any made since.
struct RecordingsView: View {
  let library: RecordingLibrary

  var body: some View {
    Group {
      if library.recordings.isEmpty {
        ContentUnavailableView(
          "No Recordings", systemImage: "film.stack",
          description: Text("Recordings made while monitoring show up here."))
      } else {
        List(library.recordings, selection: Bindable(library).selectedID) { recording in
          VStack(alignment: .leading) {
            Text(
              recording.info.startedAt,
              format: .dateTime.year().month().day().hour().minute().second())
            Text(recording.contentsName)
              .font(.caption)
              .foregroundStyle(.secondary)
          }
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier(recording.id)
        }
      }
    }
    .toolbar {
      ToolbarItemGroup(placement: .primaryAction) {
        Button("Play", systemImage: "play", action: library.playSelected)
          .disabled(library.selected == nil)
        Button("Open", systemImage: "arrow.up.forward.app", action: library.openSelected)
          .disabled(library.selected == nil)
        Button("Show in Finder", systemImage: "folder", action: library.revealSelected)
          .disabled(library.selected == nil)
        Button("Delete", systemImage: "trash", action: library.confirmDeletingSelected)
          .disabled(library.selected == nil)
      }
    }
    .onDeleteCommand(perform: library.confirmDeletingSelected)
    .alert("Delete this recording?", isPresented: Bindable(library).isConfirmingDeletion) {
      Button("Delete", role: .destructive, action: library.deleteSelected)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Its movies are deleted permanently and can't be restored.")
    }
    .task { library.refresh() }
  }
}
