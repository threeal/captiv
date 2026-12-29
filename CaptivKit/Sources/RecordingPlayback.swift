import Foundation

/// What's known about a movie once it's loaded.
public struct LoadedMovie: Equatable {
  /// How long it plays, in seconds.
  public var duration: TimeInterval

  /// Its picture's width over its height, or nil when it has no picture, only sound.
  public var aspectRatio: Double?

  public init(duration: TimeInterval, aspectRatio: Double?) {
    self.duration = duration
    self.aspectRatio = aspectRatio
  }
}

/// A recording's two movies, each loaded, or nil when it wasn't asked for or can't be read.
public struct LoadedMovies: Equatable {
  public var console: LoadedMovie?
  public var player: LoadedMovie?

  public init(console: LoadedMovie? = nil, player: LoadedMovie? = nil) {
    self.console = console
    self.player = player
  }
}

/// A time within each of a recording's two movies, or nil for one it doesn't have.
///
/// A negative time is before the movie begins, so that it starts playing that many seconds later.
public struct MovieTimes: Equatable {
  public var console: TimeInterval?
  public var player: TimeInterval?

  public init(console: TimeInterval? = nil, player: TimeInterval? = nil) {
    self.console = console
    self.player = player
  }
}

/// Plays a recording's two movies together, showing each in a view of its own.
public protocol RecordingPlayback {
  /// Shows the console's movie.
  var consolePreview: any VideoPreview { get }

  /// Shows the player's movie.
  var playerPreview: any VideoPreview { get }

  /// Loads the movies at the given paths among the recordings, in place of any loaded before, leaving out one whose
  /// path is nil.
  func load(console: String?, player: String?) async -> LoadedMovies

  /// Mirrors the player's movie as it shows, or shows it as recorded.
  func mirrorPlayer(_ mirrored: Bool)

  /// Shows each movie still, at the given time within it, or at its start for a negative time.
  func pause(at times: MovieTimes)

  /// Plays each movie from the given time within it, starting all of them at the given moment, and starting one at a
  /// negative time that many seconds later, from its beginning.
  func play(from times: MovieTimes, at start: Date)

  /// Stops playing and lets go of the movies.
  func stop()
}

/// Plays nothing, reporting each movie asked for as a minute and a half long, the console's in a wide picture and the
/// player's in a 4:3 one.
public struct SilentRecordingPlayback: RecordingPlayback {
  public init() {}

  public var consolePreview: any VideoPreview {
    BlankVideoPreview()
  }

  public var playerPreview: any VideoPreview {
    BlankVideoPreview()
  }

  public func load(console: String?, player: String?) async -> LoadedMovies {
    LoadedMovies(
      console: console.map { _ in LoadedMovie(duration: 90, aspectRatio: 16 / 9) },
      player: player.map { _ in LoadedMovie(duration: 90, aspectRatio: 4 / 3) })
  }

  public func mirrorPlayer(_ mirrored: Bool) {}

  public func pause(at times: MovieTimes) {}

  public func play(from times: MovieTimes, at start: Date) {}

  public func stop() {}
}
