import Foundation

/// Keeps settings in user defaults, as JSON under one key that also holds the version of its layout.
///
/// Each version's layout is read by its own case, so settings saved by an earlier version of Captiv keep working after
/// the layout changes. Settings from an unknown version, or that aren't JSON, are read as empty ones, and within a
/// known version, a value that's missing or can't be read falls back to unset without losing the others.
public struct UserDefaultsSettingsStore: SettingsStore {
  static let key = "settings"

  private let defaults: UserDefaults

  public init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  public func load() -> CaptureSettings {
    guard let data = defaults.data(forKey: Self.key) else { return CaptureSettings() }
    return (try? JSONDecoder().decode(StoredSettings.self, from: data))?.settings
      ?? CaptureSettings()
  }

  public func save(_ settings: CaptureSettings) {
    if let data = try? JSONEncoder().encode(Version1(settings)) {
      defaults.set(data, forKey: Self.key)
    }
  }
}

/// Saved settings in any version's layout, read by first reading the version, then the rest as that version lays it out.
private struct StoredSettings: Decodable {
  private enum CodingKeys: String, CodingKey {
    case version
  }

  let settings: CaptureSettings

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    switch try container.decode(Int.self, forKey: .version) {
    case 1:
      settings = try Version1(from: decoder).settings
    default:
      settings = CaptureSettings()
    }
  }
}

/// The first layout of the saved settings.
private struct Version1: Codable {
  /// An input, or choosing none when it has no ID.
  struct Input: Codable {
    var id: String?
    var name: String?
  }

  struct CameraPlacement: Codable {
    var x: Double
    var y: Double
    var width: Double
  }

  struct AudioMode: Codable {
    var sampleRate: Double
    var channelCount: Int
    var bitDepth: Int
  }

  struct VideoMode: Codable {
    var encoding: String
    var width: Int
    var height: Int
    var frameRate: Double
  }

  private enum CodingKeys: String, CodingKey {
    case version, audioInput, videoInput, cameraInput, cameraPlacement, mirrorsCamera,
      microphoneInput
    case audioModes
    case videoModes, cameraModes, microphoneModes, recordingQuality
  }

  var audioInput: Input?
  var videoInput: Input?
  var cameraInput: Input?
  var cameraPlacement: CameraPlacement?
  var mirrorsCamera: Bool?
  var microphoneInput: Input?
  var audioModes: [String: AudioMode]?
  var videoModes: [String: VideoMode]?
  var cameraModes: [String: VideoMode]?
  var microphoneModes: [String: AudioMode]?
  var recordingQuality: Int?

  init(_ settings: CaptureSettings) {
    audioInput = settings.audioInput.map(Self.input)
    videoInput = settings.videoInput.map(Self.input)
    cameraInput = settings.cameraInput.map(Self.input)
    microphoneInput = settings.microphoneInput.map(Self.input)
    cameraPlacement = settings.cameraPlacement.map {
      CameraPlacement(x: $0.x, y: $0.y, width: $0.width)
    }
    mirrorsCamera = settings.mirrorsCamera
    audioModes = settings.audioModes.mapValues(Self.mode)
    videoModes = settings.videoModes.mapValues(Self.mode)
    cameraModes = settings.cameraModes.mapValues(Self.mode)
    microphoneModes = settings.microphoneModes.mapValues(Self.mode)
    recordingQuality = settings.recordingQuality
  }

  /// Reads each value on its own, leaving one that's missing or can't be read unset.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    audioInput = try? container.decodeIfPresent(Input.self, forKey: .audioInput)
    videoInput = try? container.decodeIfPresent(Input.self, forKey: .videoInput)
    cameraInput = try? container.decodeIfPresent(Input.self, forKey: .cameraInput)
    microphoneInput = try? container.decodeIfPresent(Input.self, forKey: .microphoneInput)
    cameraPlacement = try? container.decodeIfPresent(
      CameraPlacement.self, forKey: .cameraPlacement)
    mirrorsCamera = try? container.decodeIfPresent(Bool.self, forKey: .mirrorsCamera)
    audioModes = try? container.decodeIfPresent([String: AudioMode].self, forKey: .audioModes)
    videoModes = try? container.decodeIfPresent([String: VideoMode].self, forKey: .videoModes)
    cameraModes = try? container.decodeIfPresent([String: VideoMode].self, forKey: .cameraModes)
    microphoneModes = try? container.decodeIfPresent(
      [String: AudioMode].self, forKey: .microphoneModes)
    recordingQuality = try? container.decodeIfPresent(Int.self, forKey: .recordingQuality)
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(1, forKey: .version)
    try container.encodeIfPresent(audioInput, forKey: .audioInput)
    try container.encodeIfPresent(videoInput, forKey: .videoInput)
    try container.encodeIfPresent(cameraInput, forKey: .cameraInput)
    try container.encodeIfPresent(microphoneInput, forKey: .microphoneInput)
    try container.encodeIfPresent(cameraPlacement, forKey: .cameraPlacement)
    try container.encodeIfPresent(mirrorsCamera, forKey: .mirrorsCamera)
    try container.encodeIfPresent(audioModes, forKey: .audioModes)
    try container.encodeIfPresent(videoModes, forKey: .videoModes)
    try container.encodeIfPresent(cameraModes, forKey: .cameraModes)
    try container.encodeIfPresent(microphoneModes, forKey: .microphoneModes)
    try container.encodeIfPresent(recordingQuality, forKey: .recordingQuality)
  }

  var settings: CaptureSettings {
    CaptureSettings(
      audioInput: audioInput.map(Self.setting),
      videoInput: videoInput.map(Self.setting),
      cameraInput: cameraInput.map(Self.setting),
      cameraPlacement: cameraPlacement.map {
        CaptivKit.CameraPlacement(x: $0.x, y: $0.y, width: $0.width)
      },
      mirrorsCamera: mirrorsCamera,
      microphoneInput: microphoneInput.map(Self.setting),
      audioModes: (audioModes ?? [:]).mapValues(Self.setting),
      videoModes: (videoModes ?? [:]).mapValues(Self.setting),
      cameraModes: (cameraModes ?? [:]).mapValues(Self.setting),
      microphoneModes: (microphoneModes ?? [:]).mapValues(Self.setting),
      recordingQuality: recordingQuality
    )
  }

  private static func input(_ setting: InputSetting) -> Input {
    switch setting {
    case .noInput: Input()
    case .input(let input): Input(id: input.id, name: input.name)
    }
  }

  private static func mode(_ setting: VideoModeSetting) -> VideoMode {
    VideoMode(
      encoding: setting.encoding, width: setting.width, height: setting.height,
      frameRate: setting.frameRate)
  }

  private static func setting(_ mode: VideoMode) -> VideoModeSetting {
    VideoModeSetting(
      encoding: mode.encoding, width: mode.width, height: mode.height, frameRate: mode.frameRate)
  }

  private static func mode(_ setting: AudioModeSetting) -> AudioMode {
    AudioMode(
      sampleRate: setting.sampleRate, channelCount: setting.channelCount,
      bitDepth: setting.bitDepth)
  }

  private static func setting(_ mode: AudioMode) -> AudioModeSetting {
    AudioModeSetting(
      sampleRate: mode.sampleRate, channelCount: mode.channelCount, bitDepth: mode.bitDepth)
  }

  private static func setting(_ input: Input) -> InputSetting {
    guard let id = input.id else { return .noInput }
    return .input(CaptureInput(id: id, name: input.name ?? id))
  }
}
