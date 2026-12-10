/// Reports how loud the playing audio input is right now.
public protocol AudioLevelSource {
  /// The loudest channel's average power in dB, from about -160 for silence to 0 for full scale, or nil when nothing plays.
  func level() -> Float?
}

/// Always reports the same level.
public struct FixedAudioLevel: AudioLevelSource {
  private let decibels: Float?

  public init(decibels: Float?) {
    self.decibels = decibels
  }

  public func level() -> Float? {
    decibels
  }
}
