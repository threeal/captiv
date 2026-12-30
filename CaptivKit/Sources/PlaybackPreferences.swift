import Foundation

/// Keeps how each recording is preferred to play back, apart from what was recorded.
public protocol PlaybackPreferences {
  /// How many seconds later the player's movie of the recording with the given ID plays, negative for earlier, or 0
  /// when it isn't shifted.
  func playerShift(of recordingID: Recording.ID) -> TimeInterval

  /// Plays the player's movie of the recording with the given ID the given number of seconds later from now on,
  /// negative for earlier.
  func setPlayerShift(_ shift: TimeInterval, of recordingID: Recording.ID)
}

/// Keeps playback preferences only while running, for stand-ins and previews.
public final class InMemoryPlaybackPreferences: PlaybackPreferences {
  private var playerShifts: [Recording.ID: TimeInterval] = [:]

  public init() {}

  public func playerShift(of recordingID: Recording.ID) -> TimeInterval {
    playerShifts[recordingID] ?? 0
  }

  public func setPlayerShift(_ shift: TimeInterval, of recordingID: Recording.ID) {
    playerShifts[recordingID] = shift
  }
}
