import Foundation
import Testing

@testable import CaptivKit

/// A folder made at the given time, with the given files.
private func folder(
  _ name: String, _ fileNames: Set<String>, info: Data? = nil
) -> RecordingFolder {
  RecordingFolder(
    name: name, fileNames: fileNames, info: info, created: Date(timeIntervalSince1970: 100))
}

@Test func recordingTakesItsStartFromItsFolderName() throws {
  let recording = try #require(
    Recording(folder: folder("2026-12-13-21-04-11-482", ["console.mov", "player.mov"])))
  #expect(recording.id == "2026-12-13-21-04-11-482")
  #expect(captureTimestamp(at: recording.info.startedAt) == "2026-12-13-21-04-11-482")
  #expect(recording.movieNames == ["console.mov", "player.mov"])
  #expect(recording.contentsName == "Console and player")
}

@Test func recordingTakesItsStartFromItsInfoOverItsFolder() throws {
  let startedAt = Date(timeIntervalSince1970: 1_798_268_733.5)
  let info = try RecordingInfo(startedAt: startedAt, console: RecordingInfo.Console(start: 0))
    .jsonData()
  let recording = try #require(
    Recording(folder: folder("2026-12-13-21-04-11-482", ["console.mov"], info: info)))
  #expect(recording.info.startedAt == startedAt)
  #expect(recording.movieNames == ["console.mov"])
  #expect(recording.contentsName == "Console only")
}

@Test func recordingTakesItsStartFromWhenItsFolderWasMadeWhenNothingElseTells() throws {
  let recording = try #require(Recording(folder: folder("renamed", ["player.mov", "notes.txt"])))
  #expect(recording.info.startedAt == Date(timeIntervalSince1970: 100))
  #expect(recording.movieNames == ["player.mov"])
  #expect(recording.contentsName == "Player only")
}

@Test func folderWithoutMoviesIsNotARecording() {
  #expect(Recording(folder: folder("2026-12-13-21-04-11-482", ["recording.json"])) == nil)
}

@Test func libraryListsRecordingsNewestFirst() {
  let library = RecordingLibrary(
    store: FakeRecordingStore([
      folder("2026-12-12-20-30-05-019", ["console.mov"]),
      folder("2026-12-13-21-04-11-482", ["player.mov"]),
      folder("empty", []),
      folder("2026-12-01-08-00-00-000", ["console.mov"]),
    ]))
  library.refresh()
  #expect(
    library.recordings.map(\.id) == [
      "2026-12-13-21-04-11-482", "2026-12-12-20-30-05-019", "2026-12-01-08-00-00-000",
    ])
}

@Test func libraryActsOnTheSelectedRecordingOnly() {
  let store = FakeRecordingStore([
    folder("2026-12-13-21-04-11-482", ["console.mov", "player.mov"])
  ])
  let library = RecordingLibrary(store: store)
  library.refresh()
  library.openSelected()
  library.revealSelected()
  library.confirmDeletingSelected()
  library.deleteSelected()
  #expect(store.opened.isEmpty)
  #expect(store.revealed.isEmpty)
  #expect(!library.isConfirmingDeletion)
  #expect(store.deleted.isEmpty)

  library.selectedID = "2026-12-13-21-04-11-482"
  library.openSelected()
  library.revealSelected()
  #expect(store.opened.map(\.fileNames) == [["console.mov", "player.mov"]])
  #expect(store.opened.map(\.folder) == ["2026-12-13-21-04-11-482"])
  #expect(store.revealed == ["2026-12-13-21-04-11-482"])
}

@Test func libraryDeletesTheSelectedRecordingAfterAsking() {
  let store = FakeRecordingStore([
    folder("2026-12-13-21-04-11-482", ["console.mov"]),
    folder("2026-12-12-20-30-05-019", ["console.mov"]),
  ])
  let library = RecordingLibrary(store: store)
  library.refresh()
  library.selectedID = "2026-12-12-20-30-05-019"
  library.confirmDeletingSelected()
  #expect(library.isConfirmingDeletion)
  library.deleteSelected()
  #expect(store.deleted == ["2026-12-12-20-30-05-019"])
  #expect(library.recordings.map(\.id) == ["2026-12-13-21-04-11-482"])
  #expect(library.selectedID == nil)
}

@Test func libraryKeepsTheSelectionWhileItsRecordingIsListed() {
  let store = FakeRecordingStore([folder("2026-12-13-21-04-11-482", ["console.mov"])])
  let library = RecordingLibrary(store: store)
  library.refresh()
  library.selectedID = "2026-12-13-21-04-11-482"
  store.list.append(folder("2026-12-14-09-00-00-000", ["console.mov"]))
  library.refresh()
  #expect(library.selectedID == "2026-12-13-21-04-11-482")
  #expect(library.recordings.count == 2)
}
