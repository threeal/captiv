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

  /// The sample rate as the picker shows it, such as "48 kHz", in the user's locale.
  public static func sampleRateName(_ sampleRate: Double) -> String {
    "\((sampleRate / 1000).formatted(.number.precision(.fractionLength(0...1)))) kHz"
  }

  /// The number of channels as the picker shows it, such as "Stereo".
  public static func channelCountName(_ channelCount: Int) -> String {
    switch channelCount {
    case 1: "Mono"
    case 2: "Stereo"
    default: "\(channelCount) channels"
    }
  }

  /// The bit depth as the picker shows it, such as "16-bit".
  public static func bitDepthName(_ bitDepth: Int) -> String {
    "\(bitDepth)-bit"
  }
}

extension [AudioMode] {
  /// The sample rates of the modes, highest first.
  var sampleRates: [Double] {
    Set(map(\.sampleRate)).sorted(by: >)
  }

  /// The numbers of channels the given mode's sample rate comes with, most first.
  func channelCounts(matching mode: AudioMode) -> [Int] {
    Set(filter { $0.sampleRate == mode.sampleRate }.map(\.channelCount)).sorted(by: >)
  }

  /// The bit depths the given mode's sample rate and number of channels come in, deepest first.
  func bitDepths(matching mode: AudioMode) -> [Int] {
    Set(
      filter { $0.sampleRate == mode.sampleRate && $0.channelCount == mode.channelCount }
        .map(\.bitDepth)
    ).sorted(by: >)
  }

  /// The mode at the given sample rate closest to the given number of channels and bit depth.
  ///
  /// It takes the number of channels nearest the given one, then the bit depth nearest the given one, each the higher
  /// of two equally near.
  func closest(sampleRate: Double, channelCount: Int, bitDepth: Int) -> AudioMode? {
    let atRate = filter { $0.sampleRate == sampleRate }
    guard let channels = Self.nearest(atRate.map(\.channelCount), to: channelCount) else {
      return nil
    }
    let withChannels = atRate.filter { $0.channelCount == channels }
    let depth = Self.nearest(withChannels.map(\.bitDepth), to: bitDepth)
    return withChannels.first { $0.bitDepth == depth }
  }

  /// The value nearest the target, the higher of two equally near.
  private static func nearest(_ values: [Int], to target: Int) -> Int? {
    values.min { first, second in
      let firstDistance = abs(first - target)
      let secondDistance = abs(second - target)
      return firstDistance < secondDistance || (firstDistance == secondDistance && first > second)
    }
  }
}

/// Lists the modes of audio inputs.
public protocol AudioModeProvider {
  /// The modes the audio input with the given ID provides.
  func modes(ofInputID inputID: String) -> [AudioMode]

  /// The ID of the mode the audio input with the given ID is in now, if it's one of its listed modes.
  func activeModeID(ofInputID inputID: String) -> String?
}

/// The same few common modes for every input, starting in the first.
public struct SampleAudioModes: AudioModeProvider {
  private static let modes = [
    AudioMode(id: "48k-stereo-16", sampleRate: 48000, channelCount: 2, bitDepth: 16),
    AudioMode(id: "48k-stereo-24", sampleRate: 48000, channelCount: 2, bitDepth: 24),
    AudioMode(id: "48k-mono-16", sampleRate: 48000, channelCount: 1, bitDepth: 16),
    AudioMode(id: "44k-stereo-16", sampleRate: 44100, channelCount: 2, bitDepth: 16),
  ]

  public init() {}

  public func modes(ofInputID inputID: String) -> [AudioMode] {
    Self.modes
  }

  public func activeModeID(ofInputID inputID: String) -> String? {
    Self.modes.first?.id
  }
}
