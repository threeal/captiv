/// One way a video input can capture: an encoding, a resolution, and a frame rate.
public struct VideoMode: Equatable, Identifiable {
  public let id: String
  public let encoding: String
  public let width: Int
  public let height: Int
  public let frameRate: Double

  public init(id: String, encoding: String, width: Int, height: Int, frameRate: Double) {
    self.id = id
    self.encoding = encoding
    self.width = width
    self.height = height
    self.frameRate = frameRate
  }

  /// The mode as the picker shows it, such as "YUV 4:2:0, 1920×1080, 60 fps".
  public var name: String {
    let rate = frameRate.formatted(.number.precision(.fractionLength(0...2)))
    return "\(encoding), \(width)×\(height), \(rate) fps"
  }

  /// Whether the other mode differs from this one only in frame rate.
  public func hasSameFormat(as other: VideoMode) -> Bool {
    encoding == other.encoding && width == other.width && height == other.height
  }
}

/// Lists the modes of video inputs.
public protocol VideoModeProvider {
  /// The modes the video input with the given ID provides.
  func modes(ofInputID inputID: String) -> [VideoMode]

  /// The ID of the mode the video input with the given ID is in now, if it's one of its listed modes.
  func activeModeID(ofInputID inputID: String) -> String?
}

/// The same few common modes for every input, starting in the first.
public struct SampleVideoModes: VideoModeProvider {
  private static let modes = [
    VideoMode(id: "1080p60", encoding: "YUV 4:2:0", width: 1920, height: 1080, frameRate: 60),
    VideoMode(id: "1080p30", encoding: "YUV 4:2:0", width: 1920, height: 1080, frameRate: 30),
    VideoMode(id: "720p60", encoding: "YUV 4:2:0", width: 1280, height: 720, frameRate: 60),
  ]

  public init() {}

  public func modes(ofInputID inputID: String) -> [VideoMode] {
    Self.modes
  }

  public func activeModeID(ofInputID inputID: String) -> String? {
    Self.modes.first?.id
  }
}
