import Foundation

/// Where a recording's movies sit on one timeline, which starts as the first of them starts and ends as the last of
/// them ends.
public struct RecordingTimeline: Equatable {
  /// How many seconds into the timeline the console's movie starts, or nil when it isn't on it.
  public let consoleOffset: TimeInterval?

  /// How many seconds into the timeline the player's movie starts, or nil when it isn't on it.
  public let playerOffset: TimeInterval?

  /// How long the timeline is, in seconds.
  public let length: TimeInterval

  /// The timeline of the given loaded movies, each starting when the info says, the player's the given number of
  /// seconds later, or earlier when negative, leaving out one that isn't loaded.
  public init(info: RecordingInfo, movies: LoadedMovies, playerShift: TimeInterval = 0) {
    let consoleStart = movies.console.flatMap { _ in info.console?.start }
    let playerStart = movies.player.flatMap { _ in info.player.map { $0.start + playerShift } }
    let origin = [consoleStart, playerStart].compactMap(\.self).min() ?? 0
    consoleOffset = consoleStart.map { $0 - origin }
    playerOffset = playerStart.map { $0 - origin }
    let consoleEnd = consoleOffset.flatMap { offset in movies.console.map { offset + $0.duration } }
    let playerEnd = playerOffset.flatMap { offset in movies.player.map { offset + $0.duration } }
    length = [consoleEnd, playerEnd].compactMap(\.self).max() ?? 0
  }

  /// The time within each movie at the given time on the timeline, negative for one that hasn't started yet.
  public func movieTimes(at time: TimeInterval) -> MovieTimes {
    MovieTimes(console: consoleOffset.map { time - $0 }, player: playerOffset.map { time - $0 })
  }
}
