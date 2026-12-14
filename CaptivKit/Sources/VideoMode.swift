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

  public var resolution: VideoResolution {
    VideoResolution(width: width, height: height)
  }

  /// The frame rate as the picker shows it, such as "60 fps", in the user's locale.
  public static func frameRateName(_ frameRate: Double) -> String {
    "\(frameRate.formatted(.number.precision(.fractionLength(0...2)))) fps"
  }
}

/// A video mode's width and height in pixels.
public struct VideoResolution: Hashable {
  public let width: Int
  public let height: Int

  public init(width: Int, height: Int) {
    self.width = width
    self.height = height
  }

  /// The resolution as the picker shows it, such as "1920×1080".
  public var name: String {
    "\(width)×\(height)"
  }

  var pixelCount: Int {
    width * height
  }
}

extension [VideoMode] {
  /// The encodings of the modes, in the order they're listed.
  var encodings: [String] {
    map(\.encoding).reduce(into: []) { encodings, encoding in
      if !encodings.contains(encoding) {
        encodings.append(encoding)
      }
    }
  }

  /// The resolutions the given mode's encoding comes in, largest first.
  func resolutions(matching mode: VideoMode) -> [VideoResolution] {
    Set(filter { $0.encoding == mode.encoding }.map(\.resolution))
      .sorted { $0.pixelCount > $1.pixelCount }
  }

  /// The frame rates the given mode's encoding and resolution come in, fastest first.
  func frameRates(matching mode: VideoMode) -> [Double] {
    Set(
      filter { $0.encoding == mode.encoding && $0.resolution == mode.resolution }.map(\.frameRate)
    )
    .sorted(by: >)
  }

  /// The mode in the given encoding closest to the given resolution and frame rate.
  ///
  /// It keeps the resolution when the encoding has it, or takes the encoding's largest one otherwise, then takes the
  /// frame rate nearest the given one, the higher of two equally near.
  func closest(encoding: String, resolution: VideoResolution, frameRate: Double) -> VideoMode? {
    let inEncoding = filter { $0.encoding == encoding }
    let largest = inEncoding.map(\.resolution.pixelCount).max()
    let sameResolution = inEncoding.filter { $0.resolution == resolution }
    let candidates =
      sameResolution.isEmpty
      ? inEncoding.filter { $0.resolution.pixelCount == largest } : sameResolution
    return candidates.min { first, second in
      let firstDistance = abs(first.frameRate - frameRate)
      let secondDistance = abs(second.frameRate - frameRate)
      return firstDistance < secondDistance
        || (firstDistance == secondDistance && first.frameRate > second.frameRate)
    }
  }
}

/// Lists the modes of video inputs.
public protocol VideoModeProvider {
  /// The modes the video input with the given ID provides.
  func modes(ofInputID inputID: String) -> [VideoMode]

  /// The ID of the mode the video input with the given ID is in now, if it's one of its listed modes.
  func activeModeID(ofInputID inputID: String) -> String?
}

/// The same few common modes for every input, in two encodings, starting in the first.
public struct SampleVideoModes: VideoModeProvider {
  private static let modes = [
    VideoMode(id: "1080p60", encoding: "YUV 4:2:0", width: 1920, height: 1080, frameRate: 60),
    VideoMode(id: "1080p30", encoding: "YUV 4:2:0", width: 1920, height: 1080, frameRate: 30),
    VideoMode(id: "720p60", encoding: "YUV 4:2:0", width: 1280, height: 720, frameRate: 60),
    VideoMode(id: "mjpeg1080p30", encoding: "MJPEG", width: 1920, height: 1080, frameRate: 30),
    VideoMode(id: "mjpeg720p60", encoding: "MJPEG", width: 1280, height: 720, frameRate: 60),
  ]

  public init() {}

  public func modes(ofInputID inputID: String) -> [VideoMode] {
    Self.modes
  }

  public func activeModeID(ofInputID inputID: String) -> String? {
    Self.modes.first?.id
  }
}
