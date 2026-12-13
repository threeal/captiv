/// One way an audio input can capture: a sample rate, a number of channels, and a bit depth.
public struct AudioMode: Equatable, Identifiable {
  public let id: String
  public let sampleRate: Double
  public let channelCount: Int
  public let bitDepth: Int

  public init(id: String, sampleRate: Double, channelCount: Int, bitDepth: Int) {
    self.id = id
    self.sampleRate = sampleRate
    self.channelCount = channelCount
    self.bitDepth = bitDepth
  }

  /// The mode as the picker shows it, such as "48 kHz, stereo, 16-bit", with the rate in the user's locale.
  public var name: String {
    let rate = (sampleRate / 1000).formatted(.number.precision(.fractionLength(0...1)))
    let channels =
      switch channelCount {
      case 1: "mono"
      case 2: "stereo"
      default: "\(channelCount) channels"
      }
    return "\(rate) kHz, \(channels), \(bitDepth)-bit"
  }
}

/// Lists the modes of audio inputs.
public protocol AudioModeProvider {
  /// The modes the audio input with the given ID provides.
  func modes(ofInputID inputID: String) -> [AudioMode]

  /// The ID of the mode the audio input with the given ID is in now, if it's one of its listed modes.
  func activeModeID(ofInputID inputID: String) -> String?
}

/// The same two common modes for every input, starting in the first.
public struct SampleAudioModes: AudioModeProvider {
  private static let modes = [
    AudioMode(id: "48k", sampleRate: 48000, channelCount: 2, bitDepth: 16),
    AudioMode(id: "44k", sampleRate: 44100, channelCount: 2, bitDepth: 16),
  ]

  public init() {}

  public func modes(ofInputID inputID: String) -> [AudioMode] {
    Self.modes
  }

  public func activeModeID(ofInputID inputID: String) -> String? {
    Self.modes.first?.id
  }
}
