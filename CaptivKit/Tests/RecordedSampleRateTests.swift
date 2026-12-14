import Testing

@testable import CaptivKit

@Test func recordedSampleRateKeepsRatesUpTo48kHz() {
  #expect(recordedSampleRate(capturedAt: 44100) == 44100)
  #expect(recordedSampleRate(capturedAt: 48000) == 48000)
}

@Test func recordedSampleRateLowersHigherRatesTo44Or48kHz() {
  #expect(recordedSampleRate(capturedAt: 88200) == 44100)
  #expect(recordedSampleRate(capturedAt: 96000) == 48000)
  #expect(recordedSampleRate(capturedAt: 176400) == 44100)
  #expect(recordedSampleRate(capturedAt: 192000) == 48000)
}
