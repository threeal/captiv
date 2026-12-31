import Foundation

/// Keeps playback preferences in user defaults, as JSON under one key that also holds the version of its layout,
/// leaving out recordings played as recorded.
///
/// Each version's layout is read by its own case. Preferences from an unknown version, or that aren't JSON, are read as
/// none, and within a known version, a recording's shift that's missing or can't be read falls back to none without
/// losing the others.
public struct UserDefaultsPlaybackPreferences: PlaybackPreferences {
  static let key = "playbackPreferences"

  private let defaults: UserDefaults

  public init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  public func playerShift(of recordingID: Recording.ID) -> TimeInterval {
    load()[recordingID]?.playerShift ?? 0
  }

  public func setPlayerShift(_ shift: TimeInterval, of recordingID: Recording.ID) {
    var recordings = load()
    recordings[recordingID] = shift == 0 ? nil : Version1.Recording(playerShift: shift)
    if let data = try? JSONEncoder().encode(Version1(recordings: recordings)) {
      defaults.set(data, forKey: Self.key)
    }
  }

  private func load() -> [Recording.ID: Version1.Recording] {
    guard let data = defaults.data(forKey: Self.key) else { return [:] }
    return (try? JSONDecoder().decode(StoredPlaybackPreferences.self, from: data))?.recordings
      ?? [:]
  }
}

/// Saved playback preferences in any version's layout, read by first reading the version, then the rest as that version
/// lays it out.
private struct StoredPlaybackPreferences: Decodable {
  private enum CodingKeys: String, CodingKey {
    case version
  }

  let recordings: [Recording.ID: Version1.Recording]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    switch try container.decode(Int.self, forKey: .version) {
    case 1:
      recordings = try Version1(from: decoder).recordings
    default:
      recordings = [:]
    }
  }
}

/// The first layout of the saved playback preferences.
private struct Version1: Codable {
  /// How a recording is preferred to play back.
  struct Recording: Codable {
    private enum CodingKeys: String, CodingKey {
      case playerShift
    }

    var playerShift: TimeInterval

    init(playerShift: TimeInterval) {
      self.playerShift = playerShift
    }

    init(from decoder: any Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      playerShift = (try? container.decode(TimeInterval.self, forKey: .playerShift)) ?? 0
    }
  }

  private enum CodingKeys: String, CodingKey {
    case version, recordings
  }

  var recordings: [String: Recording]

  init(recordings: [String: Recording]) {
    self.recordings = recordings
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    recordings = (try? container.decode([String: Recording].self, forKey: .recordings)) ?? [:]
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(1, forKey: .version)
    try container.encode(recordings, forKey: .recordings)
  }
}
