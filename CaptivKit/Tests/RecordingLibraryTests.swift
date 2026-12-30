import CoreGraphics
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

@Test func recordingTakesItsStartFromItsInfo() throws {
  let recording = try #require(
    Recording(folder: try folder("2026-12-13-21-04-11-482", console: true, player: true)))
  #expect(recording.id == "2026-12-13-21-04-11-482")
  #expect(recording.info.startedAt == (try start("2026-12-13-21-04-11-482")))
}

@Test func folderHoldingOtherFilesBesidesItsMoviesIsStillARecording() throws {
  #expect(
    Recording(
      folder: try folder("2026-12-11-08-00-00-000", ["player.mov", "notes.txt"], player: true))
      != nil)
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

@Test func libraryGroupsRecordingsByTheDayTheyStarted() throws {
  let newest = "2026-12-13-21-04-11-482"
  let store = FakeRecordingStore([
    try folder("2026-12-13-08-00-00-000", console: true),
    try folder(newest, console: true),
    try folder("2026-12-10-20-30-05-019", player: true),
  ])
  let now = try start(newest)
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback(), now: { now })
  library.refresh()
  var calendar = Calendar(identifier: .gregorian)
  calendar.locale = Locale(identifier: "en_US")
  let days = library.days(calendar: calendar)
  #expect(days.map(\.title) == ["Today", "December 10, 2026"])
  #expect(
    days.map { $0.items.map(\.id) } == [
      [newest, "2026-12-13-08-00-00-000"], ["2026-12-10-20-30-05-019"],
    ])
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

@Test func libraryDeletesARecordingAfterAsking() throws {
  let store = FakeRecordingStore([
    try folder("2026-12-13-21-04-11-482", console: true),
    try folder("2026-12-12-20-30-05-019", console: true),
  ])
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
  library.refresh()
  library.deletePending()
  #expect(store.deleted.isEmpty)

  library.confirmDeleting("2026-12-12-20-30-05-019")
  #expect(library.isConfirmingDeletion)
  #expect(library.pendingDeletionID == "2026-12-12-20-30-05-019")
  library.deletePending()
  #expect(store.deleted == ["2026-12-12-20-30-05-019"])
  #expect(library.recordings.map(\.id) == ["2026-12-13-21-04-11-482"])
  #expect(library.pendingDeletionID == nil)
}

@Test func libraryPlaysTheRecordingAskedForUntilClosed() throws {
  let store = FakeRecordingStore([try folder("2026-12-13-21-04-11-482", console: true)])
  let playback = FakeRecordingPlayback()
  let library = RecordingLibrary(store: store, playback: playback)
  library.refresh()
  library.play("missing")
  #expect(library.player == nil)

  library.play("2026-12-13-21-04-11-482")
  #expect(library.player?.recording.id == "2026-12-13-21-04-11-482")
  library.closePlayer()
  #expect(library.player == nil)
  #expect(playback.stops == 1)
}

@Test func previewShowsBothMoviesASecondInAndLastsAndTakesAsMuchAsThem() async throws {
  let name = "2026-12-13-21-04-11-482"
  let camera = RecordingInfo.Camera(
    placement: CameraPlacement(x: 0, y: 0, width: 0.3), mirrored: true)
  let info = RecordingInfo(
    startedAt: try start(name), console: RecordingInfo.Console(start: 0.5),
    player: RecordingInfo.Player(start: 0, camera: camera))
  let store = FakeRecordingStore([
    RecordingFolder(
      name: name, fileNames: ["console.mov", "player.mov"], info: try info.jsonData())
  ])
  store.durations = ["Captiv/\(name)/console.mov": 60, "Captiv/\(name)/player.mov": 59]
  store.sizes = ["Captiv/\(name)/console.mov": 2_000, "Captiv/\(name)/player.mov": 500]
  store.silent = ["Captiv/\(name)/player.mov"]
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
  library.refresh()
  let preview = try #require(await library.preview(of: name))
  #expect(preview.length == 60.5)
  #expect(preview.console?.frame != nil)
  #expect(preview.console?.hasSound == true)
  #expect(preview.player?.frame != nil)
  #expect(preview.player?.hasSound == false)
  #expect(preview.camera == camera)
  #expect(preview.size == 2_500)
  #expect(
    store.frameLoads.map(\.path) == ["Captiv/\(name)/console.mov", "Captiv/\(name)/player.mov"])
  #expect(store.frameLoads.map(\.time) == [RecordingLibrary.frameTime, RecordingLibrary.frameTime])
  #expect(
    store.frameLoads.map(\.maxPixelSize) == [
      RecordingLibrary.thumbnailPixelSize, RecordingLibrary.thumbnailPixelSize,
    ])

  _ = await library.preview(of: name)
  #expect(store.frameLoads.count == 2)
}

@Test func previewOfAShortSoundOnlyPlayerHasNoConsoleAndAStandardCamera() async throws {
  let name = "2026-12-13-21-04-11-482"
  let store = FakeRecordingStore([try folder(name, player: true)])
  store.durations = ["Captiv/\(name)/player.mov": 1.5]
  store.soundOnly = ["Captiv/\(name)/player.mov"]
  store.sizes = ["Captiv/\(name)/player.mov": 300]
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
  library.refresh()
  let preview = try #require(await library.preview(of: name))
  #expect(preview.length == 1.5)
  #expect(preview.console == nil)
  #expect(preview.player?.frame == nil)
  #expect(preview.player?.hasSound == true)
  #expect(preview.camera == RecordingInfo.Camera(placement: .standard, mirrored: false))
  #expect(preview.size == 300)
  #expect(store.frameLoads.map(\.path) == ["Captiv/\(name)/player.mov"])
  #expect(store.frameLoads.map(\.time) == [0.75])
}

@Test func previewShowsNeitherMovieNorSizeWhenNoneCanBeRead() async throws {
  let name = "2026-12-13-21-04-11-482"
  let store = FakeRecordingStore([try folder(name, console: true, player: true)])
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
  library.refresh()
  let preview = try #require(await library.preview(of: name))
  #expect(preview.length == nil)
  #expect(preview.console == nil)
  #expect(preview.player == nil)
  #expect(preview.size == nil)
  #expect(store.frameLoads.isEmpty)
  #expect(await library.preview(of: "missing") == nil)
}

/// A blank picture of the given size.
private func picture(width: Int, height: Int) throws -> CGImage {
  try #require(
    CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )?.makeImage())
}

@Test func cameraBoxSitsOnTheConsolesPictureInTheCamerasShape() throws {
  let console = MoviePreview(frame: try picture(width: 4, height: 3), hasSound: true)
  let player = MoviePreview(frame: try picture(width: 1, height: 1), hasSound: true)
  let preview = RecordingPreview(
    length: 60, console: console, player: player,
    camera: RecordingInfo.Camera(placement: .standard, mirrored: false), size: nil)
  let size = CGSize(width: 320, height: 180)
  #expect(
    preview.cameraFrame(of: try #require(player.frame), in: size)
      == CameraPlacement.standard.frame(
        in: CameraPlacement.pictureFrame(aspectRatio: 4.0 / 3.0, in: size), aspectRatio: 1))
}

@Test func cameraBoxTakesAMissingConsolePictureToBeWide() throws {
  let camera = try picture(width: 4, height: 3)
  let preview = RecordingPreview(
    length: 60, console: MoviePreview(frame: nil, hasSound: true),
    player: MoviePreview(frame: camera, hasSound: true),
    camera: RecordingInfo.Camera(placement: .standard, mirrored: false), size: nil)
  let size = CGSize(width: 320, height: 240)
  #expect(
    preview.cameraFrame(of: camera, in: size)
      == CameraPlacement.standard.frame(
        in: CameraPlacement.pictureFrame(
          aspectRatio: RecordingPreview.emptyPictureAspectRatio, in: size),
        aspectRatio: 4.0 / 3.0))
}

@Test func deletingARecordingForgetsItsPreview() async throws {
  let name = "2026-12-13-21-04-11-482"
  let store = FakeRecordingStore([try folder(name, console: true)])
  store.durations = ["Captiv/\(name)/console.mov": 60]
  let library = RecordingLibrary(store: store, playback: FakeRecordingPlayback())
  library.refresh()
  _ = await library.preview(of: name)
  library.confirmDeleting(name)
  library.deletePending()
  #expect(await library.preview(of: name) == nil)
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
