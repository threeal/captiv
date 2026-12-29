import CoreGraphics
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

  public init(name: String, fileNames: Set<String>, info: Data?) {
    self.name = name
    self.fileNames = fileNames
    self.info = info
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

  /// Its info, naming the movies in its folder.
  public let info: RecordingInfo

  /// The recording in the given folder, or nil when the folder isn't one: its info is missing or can't be read, names
  /// neither movie, or names a movie the folder doesn't have.
  public init?(folder: RecordingFolder) {
    guard let json = folder.info, let info = RecordingInfo(json: json),
      info.console != nil || info.player != nil,
      info.console == nil || folder.fileNames.contains(Self.movieName(Self.consoleName)),
      info.player == nil || folder.fileNames.contains(Self.movieName(Self.playerName))
    else { return nil }
    id = folder.name
    self.info = info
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

  /// The path of the console's movie among the recordings, or nil when it has none.
  public var consolePath: String? {
    info.console.map { _ in moviePath(Self.consoleName) }
  }

  /// The path of the player's movie among the recordings, or nil when it has none.
  public var playerPath: String? {
    info.player.map { _ in moviePath(Self.playerName) }
  }

  /// The path among the recordings of its movie with the given name.
  private func moviePath(_ name: String) -> String {
    "\(recordingsFolder)/\(id)/\(Self.movieName(name))"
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

  /// How long the movie at the given path among the recordings plays, in seconds, or nil when it can't be read.
  func duration(ofMovieAt path: String) async -> TimeInterval?

  /// The frame of the movie at the given path among the recordings at the given number of seconds into it, shrunk to
  /// fit the given number of pixels on its longer side, or nil when the movie has no picture or can't be read.
  func frame(ofMovieAt path: String, at time: TimeInterval, maxPixelSize: Int) async -> CGImage?
}

/// A few recordings that exist only in memory, each movie a plain picture lasting a minute and a half, deleted from
/// there, and opened or shown nowhere.
public final class SampleRecordings: RecordingStore {
  private var list = [
    SampleRecordings.sample(
      "2026-12-13-21-04-11-482",
      RecordingInfo(
        startedAt: Date(timeIntervalSince1970: 1_797_170_651.482),
        console: RecordingInfo.Console(start: 0),
        player: RecordingInfo.Player(
          start: 0.02, camera: RecordingInfo.Camera(placement: .standard, mirrored: true)))),
    SampleRecordings.sample(
      "2026-12-12-20-30-05-019",
      RecordingInfo(
        startedAt: Date(timeIntervalSince1970: 1_797_082_205.019),
        console: RecordingInfo.Console(start: 0))),
  ]

  /// A folder with the given name holding the movies the given info names, along with the info.
  private static func sample(_ name: String, _ info: RecordingInfo) -> RecordingFolder {
    var fileNames: Set<String> = []
    if info.console != nil {
      fileNames.insert("console.mov")
    }
    if info.player != nil {
      fileNames.insert("player.mov")
    }
    return RecordingFolder(name: name, fileNames: fileNames, info: try? info.jsonData())
  }

  public init() {}

  public func folders() -> [RecordingFolder] {
    list
  }

  public func open(_ fileNames: [String], inFolder name: String) {}

  public func reveal(folder name: String) {}

  public func delete(folder name: String) {
    list.removeAll { $0.name == name }
  }

  public func duration(ofMovieAt path: String) async -> TimeInterval? {
    90
  }

  public func frame(ofMovieAt path: String, at time: TimeInterval, maxPixelSize: Int) async
    -> CGImage?
  {
    SampleScreenshots.picture(of: path)
  }
}
