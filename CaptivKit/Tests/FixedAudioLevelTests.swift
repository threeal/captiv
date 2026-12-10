import Testing

@testable import CaptivKit

@Test func fixedAudioLevelReportsItsLevel() {
  #expect(FixedAudioLevel(decibels: -12).level() == -12)
  #expect(FixedAudioLevel(decibels: nil).level() == nil)
}
