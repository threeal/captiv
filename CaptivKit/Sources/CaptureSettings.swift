/// What a kind of input is set to: no input, or a particular one, whether it's connected or not.
public enum InputSetting: Equatable {
  case noInput
  case input(CaptureInput)
}

/// An audio mode as settings keep it: by what it captures, since a mode's ID only names it among its input's modes as
/// listed now.
public struct AudioModeSetting: Equatable {
  public let sampleRate: Double
  public let channelCount: Int
  public let bitDepth: Int

  public init(sampleRate: Double, channelCount: Int, bitDepth: Int) {
    self.sampleRate = sampleRate
    self.channelCount = channelCount
    self.bitDepth = bitDepth
  }

  init(_ mode: AudioMode) {
    self.init(sampleRate: mode.sampleRate, channelCount: mode.channelCount, bitDepth: mode.bitDepth)
  }

  /// The given mode closest to this one, or nil when none has its sample rate.
  func closest(in modes: [AudioMode]) -> AudioMode? {
    modes.closest(sampleRate: sampleRate, channelCount: channelCount, bitDepth: bitDepth)
  }
}

/// A video mode as settings keep it: by what it captures, since a mode's ID only names it among its input's modes as
/// listed now.
public struct VideoModeSetting: Equatable {
  public let encoding: String
  public let width: Int
  public let height: Int
  public let frameRate: Double

  public init(encoding: String, width: Int, height: Int, frameRate: Double) {
    self.encoding = encoding
    self.width = width
    self.height = height
    self.frameRate = frameRate
  }

  init(_ mode: VideoMode) {
    self.init(
      encoding: mode.encoding, width: mode.width, height: mode.height, frameRate: mode.frameRate)
  }

  /// The given mode closest to this one, or nil when none has its encoding.
  func closest(in modes: [VideoMode]) -> VideoMode? {
    modes.closest(
      encoding: encoding, resolution: VideoResolution(width: width, height: height),
      frameRate: frameRate)
  }
}

/// The settings Captiv keeps between sessions, each nil or empty until it's chosen.
public struct CaptureSettings: Equatable {
  public var audioInput: InputSetting?
  public var videoInput: InputSetting?

  /// The camera shown over the picture.
  public var cameraInput: InputSetting?

  /// Where the camera preview sits on the picture.
  public var cameraPlacement: CameraPlacement?

  /// Whether the camera preview is mirrored.
  public var mirrorsCamera: Bool?

  /// The player's microphone, recorded along with the camera.
  public var microphoneInput: InputSetting?

  /// The audio mode last chosen for each audio input, by the input's ID.
  public var audioModes: [String: AudioModeSetting]

  /// The video mode last chosen for each video input, by the input's ID.
  public var videoModes: [String: VideoModeSetting]

  /// The video mode last chosen for each camera, by the camera's ID, kept apart from the video inputs' even for the
  /// same device.
  public var cameraModes: [String: VideoModeSetting]

  /// The audio mode last chosen for each microphone, by the microphone's ID, kept apart from the audio inputs' even for
  /// the same device.
  public var microphoneModes: [String: AudioModeSetting]

  public var recordingQuality: Int?

  public init(
    audioInput: InputSetting? = nil,
    videoInput: InputSetting? = nil,
    cameraInput: InputSetting? = nil,
    cameraPlacement: CameraPlacement? = nil,
    mirrorsCamera: Bool? = nil,
    microphoneInput: InputSetting? = nil,
    audioModes: [String: AudioModeSetting] = [:],
    videoModes: [String: VideoModeSetting] = [:],
    cameraModes: [String: VideoModeSetting] = [:],
    microphoneModes: [String: AudioModeSetting] = [:],
    recordingQuality: Int? = nil
  ) {
    self.audioInput = audioInput
    self.videoInput = videoInput
    self.cameraInput = cameraInput
    self.cameraPlacement = cameraPlacement
    self.mirrorsCamera = mirrorsCamera
    self.microphoneInput = microphoneInput
    self.audioModes = audioModes
    self.videoModes = videoModes
    self.cameraModes = cameraModes
    self.microphoneModes = microphoneModes
    self.recordingQuality = recordingQuality
  }
}

/// Keeps settings between sessions.
public protocol SettingsStore {
  /// The settings saved last, or empty ones when none were saved or they can't be read.
  func load() -> CaptureSettings

  /// Saves the given settings in place of any saved before.
  func save(_ settings: CaptureSettings)
}

/// Keeps no settings: it loads empty ones and forgets what it's given.
public struct InertSettingsStore: SettingsStore {
  public init() {}

  public func load() -> CaptureSettings {
    CaptureSettings()
  }

  public func save(_ settings: CaptureSettings) {}
}
