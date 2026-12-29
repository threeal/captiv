import Observation

/// Lists the recordings, newest first, and acts on the one selected: opening its movies in other apps, showing it in
/// Finder, or deleting it permanently after asking.
@Observable
public final class RecordingLibrary {
  /// The recordings, newest first, as of the last ``refresh()``.
  public private(set) var recordings: [Recording] = []

  /// The ID of the selected recording, if any.
  public var selectedID: Recording.ID?

  /// Whether deleting the selected recording is being asked about.
  public var isConfirmingDeletion = false

  private let store: any RecordingStore

  public init(store: any RecordingStore) {
    self.store = store
  }

  /// The selected recording, if it's still listed.
  public var selected: Recording? {
    recordings.first { $0.id == selectedID }
  }

  /// Lists the recordings again, keeping the selection only while its recording is still listed.
  public func refresh() {
    recordings = store.folders().compactMap(Recording.init(folder:)).sorted {
      $0.info.startedAt > $1.info.startedAt
    }
    if selected == nil {
      selectedID = nil
    }
  }

  /// Opens the selected recording's movies, each in its default app.
  public func openSelected() {
    guard let selected else { return }
    store.open(selected.movieNames, inFolder: selected.id)
  }

  /// Shows the selected recording's folder in Finder.
  public func revealSelected() {
    guard let selected else { return }
    store.reveal(folder: selected.id)
  }

  /// Asks whether to delete the selected recording, while one is selected.
  public func confirmDeletingSelected() {
    isConfirmingDeletion = selected != nil
  }

  /// Deletes the selected recording permanently, then lists the recordings again.
  public func deleteSelected() {
    guard let selected else { return }
    store.delete(folder: selected.id)
    refresh()
  }
}
