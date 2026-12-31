import AVFoundation
import Accelerate
import CaptivKit

/// Reads how loud the movie at the given URL is all through it, by decoding its sound, or nil when it has no sound,
/// can't be read, or reading it is cancelled.
nonisolated func readLevels(ofMovieAt url: URL) async -> MovieLevels? {
  let asset = AVURLAsset(url: url)
  guard let track = try? await asset.loadTracks(withMediaType: .audio).first,
    let reader = try? AVAssetReader(asset: asset)
  else { return nil }
  let output = AVAssetReaderTrackOutput(
    track: track,
    outputSettings: [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVLinearPCMBitDepthKey: 32,
      AVLinearPCMIsFloatKey: true,
      AVLinearPCMIsNonInterleaved: false,
      AVLinearPCMIsBigEndianKey: false,
    ])
  guard reader.canAdd(output) else { return nil }
  let provider = reader.outputProvider(for: output)
  var spans: SpanPowers?
  do {
    try reader.start()
    while let ready = try await provider.next() {
      if Task.isCancelled {
        reader.cancelReading()
        return nil
      }
      ready.withUnsafeSampleBuffer { buffer in
        guard let format = buffer.formatDescription?.audioStreamBasicDescription else { return }
        if spans == nil {
          spans = SpanPowers(
            sampleRate: format.mSampleRate, channels: Int(format.mChannelsPerFrame))
        }
        try? buffer.withAudioBufferList { buffers, _ in
          for audioBuffer in buffers {
            guard let data = audioBuffer.mData else { continue }
            spans?.add(
              UnsafeBufferPointer(
                start: data.assumingMemoryBound(to: Float.self),
                count: Int(audioBuffer.mDataByteSize) / MemoryLayout<Float>.size))
          }
        }
      }
    }
  } catch {
    return nil
  }
  guard var spans else { return nil }
  spans.finishSpan()
  return MovieLevels(decibels: spans.decibels)
}

/// The loudest channel's average power in dB over each span of ``MovieLevels/interval`` seconds of interleaved 32-bit
/// float samples, added in order.
nonisolated private struct SpanPowers {
  private let framesPerSpan: Int
  private let channels: Int

  /// Each channel's sum of squared samples in the span being added to.
  private var sums: [Float]

  /// How many frames the span being added to holds so far.
  private var frames = 0

  private(set) var decibels: [Float] = []

  init(sampleRate: Double, channels: Int) {
    framesPerSpan = max(Int(sampleRate * MovieLevels.interval), 1)
    self.channels = max(channels, 1)
    sums = Array(repeating: 0, count: self.channels)
  }

  /// Adds the given interleaved samples, finishing each span as it fills.
  mutating func add(_ samples: UnsafeBufferPointer<Float>) {
    guard let base = samples.baseAddress else { return }
    let totalFrames = samples.count / channels
    var frame = 0
    while frame < totalFrames {
      let count = min(framesPerSpan - frames, totalFrames - frame)
      for channel in 0..<channels {
        var sum: Float = 0
        vDSP_svesq(
          base + frame * channels + channel, vDSP_Stride(channels), &sum, vDSP_Length(count))
        sums[channel] += sum
      }
      frames += count
      frame += count
      if frames == framesPerSpan {
        finishSpan()
      }
    }
  }

  /// Keeps the level of the span being added to, if it holds any frames, and starts the next.
  mutating func finishSpan() {
    guard frames > 0 else { return }
    let power = (sums.max() ?? 0) / Float(frames)
    decibels.append(power > 0 ? 10 * log10(power) : -160)
    sums = Array(repeating: 0, count: channels)
    frames = 0
  }
}
