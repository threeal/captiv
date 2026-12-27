import Foundation

/// What a recording's files can't tell on their own, kept as JSON in the recording's folder next to them: when the
/// recording started, when each file's first frame or sample was captured, and where the camera sat on the picture.
///
/// The JSON holds the version of its layout, so a recording made by an earlier version of Captiv can still be read
/// after the layout changes.
public struct RecordingInfo: Equatable {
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
}

/// The first layout of a recording's info.
private struct Version1: Encodable {
  struct Console: Encodable {
    var start: Double
  }

  struct Player: Encodable {
    var start: Double
    var camera: Camera?
  }

  struct Camera: Encodable {
    var x: Double
    var y: Double
    var width: Double
    var mirrored: Bool
  }

  private enum CodingKeys: String, CodingKey {
    case version, startedAt, console, player
  }

  var startedAt: String
  var console: Console?
  var player: Player?

  init(_ info: RecordingInfo, timeZone: TimeZone) {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    formatter.timeZone = timeZone
    startedAt = formatter.string(from: info.startedAt)
    console = info.console.map { Console(start: $0.start) }
    player = info.player.map { Player(start: $0.start, camera: $0.camera.map(Self.camera)) }
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(1, forKey: .version)
    try container.encode(startedAt, forKey: .startedAt)
    try container.encodeIfPresent(console, forKey: .console)
    try container.encodeIfPresent(player, forKey: .player)
  }

  private static func camera(_ camera: RecordingInfo.Camera) -> Camera {
    Camera(
      x: camera.placement.x, y: camera.placement.y, width: camera.placement.width,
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
