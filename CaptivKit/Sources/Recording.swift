import Foundation

/// The folder in the Movies folder that holds the recordings, each in a folder of its own.
public nonisolated let recordingsFolder = "Captiv"

/// A recording's folder as found among the recordings, before what's in it is made sense of.
public struct RecordingFolder: Equatable {
  /// The folder's name, such as "2026-12-13-21-04-11-482".
  public var name: String

  /// The names of the files in the folder.
  public var fileNames: Set<String>

  /// What the folder's info file holds, or nil when it has none or it can't be read.
  public var info: Data?

  /// When the folder was made.
  public var created: Date

  public init(name: String, fileNames: Set<String>, info: Data? = nil, created: Date) {
    self.name = name
    self.fileNames = fileNames
    self.info = info
    self.created = created
  }
}

/// A recording in its own folder: the console's movie, the player's movie, or both, along with its info.
public struct Recording: Identifiable, Equatable {
  /// The name of the console's movie, without its extension.
  public static let consoleName = "console"

  /// The name of the player's movie, without its extension.
  public static let playerName = "player"

  /// The name of its folder.
  public let id: String

  /// Its info, holding a file only when the folder has its movie.
  public let info: RecordingInfo

  /// The recording in the given folder, or nil when the folder has neither movie, since it then isn't one.
  ///
  /// When its info can't tell when it started, the time comes from the folder's name, or from when the folder was made
  /// when the name isn't a time either.
  public init?(folder: RecordingFolder) {
    let hasConsole = folder.fileNames.contains(Self.movieName(Self.consoleName))
    let hasPlayer = folder.fileNames.contains(Self.movieName(Self.playerName))
    guard hasConsole || hasPlayer else { return nil }
    id = folder.name
    info = RecordingInfo(
      json: folder.info,
      startedAt: captureDate(fromTimestamp: folder.name) ?? folder.created,
      hasConsole: hasConsole,
      hasPlayer: hasPlayer
    )
  }

  /// The names of its movies, the console's first.
  public var movieNames: [String] {
    var names: [String] = []
    if info.console != nil {
      names.append(Self.movieName(Self.consoleName))
    }
    if info.player != nil {
      names.append(Self.movieName(Self.playerName))
    }
    return names
  }

  /// Which movies it has, such as "Console and player".
  public var contentsName: String {
    switch (info.console != nil, info.player != nil) {
    case (true, true): "Console and player"
    case (true, false): "Console only"
    default: "Player only"
    }
  }

  /// The file name of the movie with the given name.
  private static func movieName(_ name: String) -> String {
    "\(name).mov"
  }
}

/// Finds the recordings' folders and acts on them.
public protocol RecordingStore {
  /// The folders among the recordings, in no particular order.
  func folders() -> [RecordingFolder]

  /// Opens the files with the given names in the folder with the given name, each in its default app.
  func open(_ fileNames: [String], inFolder name: String)

  /// Shows the folder with the given name in Finder.
  func reveal(folder name: String)

  /// Deletes the folder with the given name permanently, along with everything in it.
  func delete(folder name: String)
}

/// A few recordings that exist only in memory, deleted from there, and opened or shown nowhere.
public final class SampleRecordings: RecordingStore {
  private var list = [
    RecordingFolder(
      name: "2026-12-13-21-04-11-482", fileNames: ["console.mov", "player.mov"],
      created: Date(timeIntervalSince1970: 0)),
    RecordingFolder(
      name: "2026-12-12-20-30-05-019", fileNames: ["console.mov"],
      created: Date(timeIntervalSince1970: 0)),
  ]

  public init() {}

  public func folders() -> [RecordingFolder] {
    list
  }

  public func open(_ fileNames: [String], inFolder name: String) {}

  public func reveal(folder name: String) {}

  public func delete(folder name: String) {
    list.removeAll { $0.name == name }
  }
}
