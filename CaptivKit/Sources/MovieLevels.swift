import Foundation

/// How loud a movie's sound is all through it: its loudest channel's average power in dB over each span of
/// ``interval`` seconds from its start, from about -160 for silence to 0 for full scale.
nonisolated public struct MovieLevels: Equatable, Sendable {
  /// How many seconds each level spans, as often as a level meter samples.
  public static let interval: TimeInterval = 0.05

  /// The level of each span in turn, in dB.
  public let decibels: [Float]

  public init(decibels: [Float]) {
    self.decibels = decibels
  }

  /// The level in dB at the given time within the movie, or nil before it starts or after it ends.
  public func level(at time: TimeInterval) -> Float? {
    guard time >= 0 else { return nil }
    let index = Int(time / Self.interval)
    return index < decibels.count ? decibels[index] : nil
  }
}
