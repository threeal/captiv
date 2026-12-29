import Foundation
import Testing

@testable import CaptivKit

/// When the recording in the folder with the given name started, from the time the name holds.
private func start(_ name: String) throws -> Date {
  try #require(captureDate(fromTimestamp: name))
}

/// A folder with the given name holding the given files, along with info saying the recording started when the name
/// holds, with the given movies.
private func folder(
  _ name: String, _ fileNames: Set<String>, console: Bool = false, player: Bool = false
) throws -> RecordingFolder {
  let info = RecordingInfo(
    startedAt: try start(name),
    console: console ? RecordingInfo.Console(start: 0) : nil,
    player: player ? RecordingInfo.Player(start: 0) : nil)
  return RecordingFolder(name: name, fileNames: fileNames, info: try info.jsonData())
}

/// A folder with the given name holding the movies its info names, with the given movies.
private func folder(_ name: String, console: Bool = false, player: Bool = false) throws
  -> RecordingFolder
{
  var fileNames: Set<String> = []
  if console {
    fileNames.insert("console.mov")
  }
  if player {
    fileNames.insert("player.mov")
  }
  return try folder(name, fileNames, console: console, player: player)
}

@Test func recordingTakesItsStartAndMoviesFromItsInfo() throws {
  let both = try #require(
    Recording(folder: try folder("2026-12-13-21-04-11-482", console: true, player: true)))
  #expect(both.id == "2026-12-13-21-04-11-482")
  #expect(both.info.startedAt == (try start("2026-12-13-21-04-11-482")))
  #expect(both.movieNames == ["console.mov", "player.mov"])
  #expect(both.contentsName == "Console and player")

  let console = try #require(
    Recording(folder: try folder("2026-12-12-20-30-05-019", console: true)))
  #expect(console.movieNames == ["console.mov"])
  #expect(console.contentsName == "Console only")

  let player = try #require(
    Recording(
      folder: try folder("2026-12-11-08-00-00-000", ["player.mov", "notes.txt"], player: true)))
  #expect(player.movieNames == ["player.mov"])
  #expect(player.contentsName == "Player only")
}

@Test func folderWithoutReadableInfoIsNotARecording() {
  let fileNames: Set<String> = ["console.mov", "player.mov"]
  #expect(
    Recording(
      folder: RecordingFolder(name: "2026-12-13-21-04-11-482", fileNames: fileNames, info: nil))
      == nil)
  #expect(
    Recording(
      folder: RecordingFolder(
        name: "2026-12-13-21-04-11-482", fileNames: fileNames, info: Data("not json".utf8)))
      == nil)
}

@Test func folderWhoseInfoNamesNoMovieIsNotARecording() throws {
  #expect(Recording(folder: try folder("2026-12-13-21-04-11-482", ["console.mov"])) == nil)
}

@Test func folderMissingAMovieItsInfoNamesIsNotARecording() throws {
  #expect(
    Recording(
      folder: try folder("2026-12-13-21-04-11-482", ["console.mov"], console: true, player: true))
      == nil)
  #expect(
    Recording(
      folder: try folder("2026-12-13-21-04-11-482", ["player.mov"], console: true, player: true))
      == nil)
}

@Test func libraryListsRecordingsNewestFirst() throws {
  let library = RecordingLibrary(
    store: FakeRecordingStore([
      try folder("2026-12-12-20-30-05-019", console: true),
      try folder("2026-12-13-21-04-11-482", player: true),
      RecordingFolder(name: "empty", fileNames: [], info: nil),
      try folder("2026-12-01-08-00-00-000", console: true),
    ]), playback: FakeRecordingPlayback())
  library.refresh()
  #expect(
    library.recordings.map(\.id) == [
      "2026-12-13-21-04-11-482", "2026-12-12-20-30-05-019", "2026-12-01-08-00-00-000",
    ])
}

@Test func libraryActsOnTheSelectedRecordingOnly() throws {
  let store = FakeRecordingStore([
    try folder("2026-12-13-21-04-11-482", console: true, player: true)
  ])
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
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

@Test func libraryDeletesTheSelectedRecordingAfterAsking() throws {
  let store = FakeRecordingStore([
    try folder("2026-12-13-21-04-11-482", console: true),
    try folder("2026-12-12-20-30-05-019", console: true),
  ])
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
  library.refresh()
  library.selectedID = "2026-12-12-20-30-05-019"
  library.confirmDeletingSelected()
  #expect(library.isConfirmingDeletion)
  library.deleteSelected()
  #expect(store.deleted == ["2026-12-12-20-30-05-019"])
  #expect(library.recordings.map(\.id) == ["2026-12-13-21-04-11-482"])
  #expect(library.selectedID == nil)
}

@Test func libraryKeepsTheSelectionWhileItsRecordingIsListed() throws {
  let store = FakeRecordingStore([try folder("2026-12-13-21-04-11-482", console: true)])
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
  library.refresh()
  library.selectedID = "2026-12-13-21-04-11-482"
  store.list.append(try folder("2026-12-14-09-00-00-000", console: true))
  library.refresh()
  #expect(library.selectedID == "2026-12-13-21-04-11-482")
  #expect(library.recordings.count == 2)
}

@Test func libraryPlaysTheSelectedRecordingUntilClosed() throws {
  let store = FakeRecordingStore([try folder("2026-12-13-21-04-11-482", console: true)])
  let playback = FakeRecordingPlayback()
  let library = RecordingLibrary(store: store, playback: playback)
  library.refresh()
  library.playSelected()
  #expect(library.player == nil)

  library.selectedID = "2026-12-13-21-04-11-482"
  library.playSelected()
  #expect(library.player?.recording.id == "2026-12-13-21-04-11-482")
  library.closePlayer()
  #expect(library.player == nil)
  #expect(playback.stops == 1)
}

@Test func recordingTellsThePathsOfTheMoviesItHas() throws {
  let both = try #require(
    Recording(folder: try folder("2026-12-13-21-04-11-482", console: true, player: true)))
  #expect(both.consolePath == "Captiv/2026-12-13-21-04-11-482/console.mov")
  #expect(both.playerPath == "Captiv/2026-12-13-21-04-11-482/player.mov")
  let consoleOnly = try #require(
    Recording(folder: try folder("2026-12-12-20-30-05-019", console: true)))
  #expect(consoleOnly.playerPath == nil)
  let playerOnly = try #require(
    Recording(folder: try folder("2026-12-11-08-00-00-000", player: true)))
  #expect(playerOnly.consolePath == nil)
}
