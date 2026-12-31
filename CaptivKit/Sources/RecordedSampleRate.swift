/// The sample rate a recording encodes audio captured at the given rate at.
///
/// Recordings encode audio as AAC, which supports rates up to 48 kHz, so a rate up to that is kept. A higher rate is
/// lowered to 44.1 kHz when it's a multiple of it, such as 88.2 kHz, or to 48 kHz otherwise, such as from 96 kHz.
nonisolated public func recordedSampleRate(capturedAt sampleRate: Double) -> Double {
  guard sampleRate > 48000 else { return sampleRate }
  return sampleRate.truncatingRemainder(dividingBy: 44100) == 0 ? 44100 : 48000
}
