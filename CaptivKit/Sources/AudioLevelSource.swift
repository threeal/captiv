import Foundation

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

  /// The given levels without the oldest, and with the given one in dB after them.
  static func adding(_ decibels: Float?, to levels: [Double]) -> [Double] {
    Array(levels.dropFirst()) + [level(decibels)]
  }

  /// The levels of the given movie's sound leading up to the given time within it, one per ``MovieLevels/interval``,
  /// silent where it has none, such as before it starts, or all along when there's no time or no levels.
  static func window(of levels: MovieLevels?, endingAt time: TimeInterval?) -> [Double] {
    (0..<count).map { index in
      let spanTime = time.map { $0 - Double(count - 1 - index) * MovieLevels.interval }
      return level(spanTime.flatMap { levels?.level(at: $0) })
    }
  }

  /// The given level in dB, from 0 for silence, or when there's none, to 1 for full scale.
  private static func level(_ decibels: Float?) -> Double {
    Double(1 - min(max((decibels ?? silentDecibels) / silentDecibels, 0), 1))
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
