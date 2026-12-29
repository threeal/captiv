import Foundation

/// What a recording's files can't tell on their own, kept as JSON in the recording's folder next to them: when the
/// recording started, when each file's first frame or sample was captured, and where the camera sat on the picture.
///
/// The JSON holds the version of its layout, so a recording made by an earlier version of Captiv can still be read
/// after the layout changes.
public struct RecordingInfo: Equatable {
  /// The name of the file in a recording's folder that keeps its info.
  public static let fileName = "recording.json"

  /// The console's file, from the capture card.
  public struct Console: Equatable {
    /// How many seconds after the recording started the file's first frame or sample was captured, negative when it
    /// was captured just before, while already on its way as recording started.
    public var start: TimeInterval

    public init(start: TimeInterval) {
      self.start = start
    }
  }

  /// The player's file, from the camera and the microphone.
  public struct Player: Equatable {
    /// How many seconds after the recording started the file's first frame or sample was captured, negative when it
    /// was captured just before, while already on its way as recording started.
    public var start: TimeInterval

    /// How the camera showed on the picture, or nil when the file has only the microphone.
    public var camera: Camera?

    public init(start: TimeInterval, camera: Camera? = nil) {
      self.start = start
      self.camera = camera
    }
  }

  /// How the camera showed on the picture as the recording started.
  public struct Camera: Equatable {
    public var placement: CameraPlacement
    public var mirrored: Bool

    public init(placement: CameraPlacement, mirrored: Bool) {
      self.placement = placement
      self.mirrored = mirrored
    }
  }

  /// When recording started.
  public var startedAt: Date

  /// The console's file, or nil when it wasn't recorded.
  public var console: Console?

  /// The player's file, or nil when it wasn't recorded.
  public var player: Player?

  public init(startedAt: Date, console: Console? = nil, player: Player? = nil) {
    self.startedAt = startedAt
    self.console = console
    self.player = player
  }

  /// The info as JSON in the latest layout, with the start time in the given time zone.
  public func jsonData(timeZone: TimeZone = .current) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(Version1(self, timeZone: timeZone))
  }

  /// Reads info saved as JSON in any version's layout, for a recording with the given files, keeping out a file it
  /// doesn't have.
  ///
  /// Each value that's missing or can't be read falls back on its own, as does all of them when there's no JSON, it
  /// can't be read, or it's from an unknown version: the start time to the given one, each file's start to when the
  /// recording started, and the camera to its standard placement, mirrored.
  public init(json: Data?, startedAt fallbackStart: Date, hasConsole: Bool, hasPlayer: Bool) {
    let stored = json.flatMap { try? JSONDecoder().decode(StoredInfo.self, from: $0) }?.layout
    startedAt = stored?.startedAt.flatMap(Version1.date) ?? fallbackStart
    console = hasConsole ? Console(start: stored?.console?.start ?? 0) : nil
    if !hasPlayer {
      player = nil
    } else if let storedPlayer = stored?.player {
      player = Player(
        start: storedPlayer.start, camera: storedPlayer.camera.map(Version1.recordingCamera))
    } else {
      player = Player(start: 0, camera: Camera(placement: .standard, mirrored: true))
    }
  }
}

/// Saved info in any version's layout, read by first reading the version, then the rest as that version lays it out,
/// or nothing from an unknown version.
private struct StoredInfo: Decodable {
  private enum CodingKeys: String, CodingKey {
    case version
  }

  let layout: Version1?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    switch try container.decode(Int.self, forKey: .version) {
    case 1:
      layout = try Version1(from: decoder)
    default:
      layout = nil
    }
  }
}

/// The first layout of a recording's info.
private struct Version1: Codable {
  struct Console: Codable {
    var start: Double
  }

  struct Player: Codable {
    var start: Double
    var camera: Camera?
  }

  struct Camera: Codable {
    var x: Double
    var y: Double
    var width: Double
    var mirrored: Bool
  }

  private enum CodingKeys: String, CodingKey {
    case version, startedAt, console, player
  }

  var startedAt: String?
  var console: Console?
  var player: Player?

  init(_ info: RecordingInfo, timeZone: TimeZone) {
    let formatter = Self.dateFormatter()
    formatter.timeZone = timeZone
    startedAt = formatter.string(from: info.startedAt)
    console = info.console.map { Console(start: $0.start) }
    player = info.player.map { Player(start: $0.start, camera: $0.camera.map(Self.camera)) }
  }

  /// Reads each value on its own, leaving one that's missing or can't be read unset.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    startedAt = try? container.decodeIfPresent(String.self, forKey: .startedAt)
    console = try? container.decodeIfPresent(Console.self, forKey: .console)
    player = try? container.decodeIfPresent(Player.self, forKey: .player)
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(1, forKey: .version)
    try container.encodeIfPresent(startedAt, forKey: .startedAt)
    try container.encodeIfPresent(console, forKey: .console)
    try container.encodeIfPresent(player, forKey: .player)
  }

  /// The time in the given text, such as "2026-12-26T14:05:33.482+07:00", or nil when it isn't one.
  static func date(_ text: String) -> Date? {
    dateFormatter().date(from: text)
  }

  private static func dateFormatter() -> ISO8601DateFormatter {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
  }

  private static func camera(_ camera: RecordingInfo.Camera) -> Camera {
    Camera(
      x: camera.placement.x, y: camera.placement.y, width: camera.placement.width,
      mirrored: camera.mirrored)
  }

  static func recordingCamera(_ camera: Camera) -> RecordingInfo.Camera {
    RecordingInfo.Camera(
      placement: CameraPlacement(x: camera.x, y: camera.y, width: camera.width),
      mirrored: camera.mirrored)
  }
}

/// Keeps a recording's info in the recording's folder.
public protocol RecordingInfoSaver {
  /// Saves the given info into the folder at the given path among the recordings.
  func save(_ info: RecordingInfo, inFolder path: String)
}

/// Keeps no recording's info.
public struct InertRecordingInfoSaver: RecordingInfoSaver {
  public init() {}

  public func save(_ info: RecordingInfo, inFolder path: String) {}
}
