/// Reports how loud the playing audio input is right now.
public protocol AudioLevelSource {
  /// The loudest channel's average power in dB, from about -160 for silence to 0 for full scale, or nil when nothing plays.
  func level() -> Float?
}

/// Recent levels of a sound, oldest first, each from 0 for silence to 1 for full scale, as an ``AudioLevelView`` draws
/// them.
enum AudioLevels {
  /// How many recent levels are kept.
  static let count = 24

  /// The level, in dB, shown as silence; anything quieter is shown the same.
  static let silentDecibels: Float = -50

  /// Levels of silence all along.
  static let silent = Array(repeating: 0.0, count: count)

  /// The given levels without the oldest, and with the given one in dB after them, from 0 for silence, or when there's
  /// none, to 1 for full scale.
  static func adding(_ decibels: Float?, to levels: [Double]) -> [Double] {
    let level = Double(1 - min(max((decibels ?? silentDecibels) / silentDecibels, 0), 1))
    return Array(levels.dropFirst()) + [level]
  }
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
