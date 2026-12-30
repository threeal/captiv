import AVFoundation
import CaptivKit
import Synchronization

/// Measures how loud a movie's sound is as an `AVPlayer` plays it, through a tap on the player item's audio, so it reads
/// the movie's own sound whatever the volume it's played at.
///
/// A level older than ``staleInterval`` counts as none, since the tap stops being called once the movie stops playing.
nonisolated final class MovieLevelMeter: AudioLevelSource, Sendable {
  /// How long, in seconds, a measured level lasts once no newer sound comes.
  static let staleInterval = 0.25

  /// The last level measured, in dB, and when, in nanoseconds of uptime.
  private let last = Mutex<(decibels: Float, time: UInt64)?>(nil)

  func level() -> Float? {
    let now = DispatchTime.now().uptimeNanoseconds
    return last.withLock { last in
      guard let last, Double(now - last.time) / 1e9 <= Self.staleInterval else { return nil }
      return last.decibels
    }
  }

  /// Forgets the last level measured, for a movie about to replace the one measured before.
  func reset() {
    last.withLock { $0 = nil }
  }

  /// An audio mix measuring the given audio track as it plays, or nil when the tap can't be made.
  func audioMix(measuring track: AVAssetTrack) -> AVAudioMix? {
    var callbacks = MTAudioProcessingTapCallbacks(
      version: kMTAudioProcessingTapCallbacksVersion_0,
      clientInfo: Unmanaged.passRetained(self).toOpaque(),
      init: { _, clientInfo, storage in storage.pointee = clientInfo },
      finalize: { tap in
        Unmanaged<MovieLevelMeter>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release()
      },
      prepare: nil,
      unprepare: nil,
      process: { tap, frameCount, _, buffers, frameCountOut, flagsOut in
        guard
          MTAudioProcessingTapGetSourceAudio(
            tap, frameCount, buffers, flagsOut, nil, frameCountOut) == noErr
        else { return }
        Unmanaged<MovieLevelMeter>.fromOpaque(MTAudioProcessingTapGetStorage(tap))
          .takeUnretainedValue().measure(UnsafeMutableAudioBufferListPointer(buffers))
      })
    var tap: MTAudioProcessingTap?
    guard
      MTAudioProcessingTapCreate(
        kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap)
        == noErr, let tap
    else {
      Unmanaged.passUnretained(self).release()
      return nil
    }
    let parameters = AVMutableAudioMixInputParameters(track: track)
    parameters.audioTapProcessor = tap
    let mix = AVMutableAudioMix()
    mix.inputParameters = [parameters]
    return mix
  }

  /// Keeps the loudest channel's average power in the given buffers of 32-bit float samples, one channel per buffer.
  private func measure(_ buffers: UnsafeMutableAudioBufferListPointer) {
    var loudest: Float = 0
    for buffer in buffers {
      guard let data = buffer.mData else { continue }
      let samples = UnsafeBufferPointer(
        start: data.assumingMemoryBound(to: Float.self),
        count: Int(buffer.mDataByteSize) / MemoryLayout<Float>.size)
      guard !samples.isEmpty else { continue }
      let power = samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count)
      loudest = max(loudest, power)
    }
    let decibels = loudest > 0 ? 10 * log10(loudest) : -160
    let now = DispatchTime.now().uptimeNanoseconds
    last.withLock { $0 = (decibels, now) }
  }
}
