import Testing

@testable import CaptivKit

@Test func movieLevelsAreFoundBySpanWithinTheMovie() {
  let levels = MovieLevels(decibels: [-10, -20])
  #expect(levels.level(at: -0.01) == nil)
  #expect(levels.level(at: 0) == -10)
  #expect(levels.level(at: 0.06) == -20)
  #expect(levels.level(at: 0.11) == nil)
}

@Test func levelWindowEndsAtTheGivenTimeAndIsSilentWhereThereAreNoLevels() {
  let levels = MovieLevels(decibels: [0, -25])
  let window = AudioLevels.window(of: levels, endingAt: 0.05)
  #expect(window.count == AudioLevels.count)
  #expect(window.suffix(2) == [1, 0.5])
  #expect(window.dropLast(2).allSatisfy { $0 == 0 })
  #expect(AudioLevels.window(of: levels, endingAt: nil) == AudioLevels.silent)
  #expect(AudioLevels.window(of: nil, endingAt: 0.05) == AudioLevels.silent)
}
