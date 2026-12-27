import AVFoundation
import CaptivKit
import os

/// Writes the video and audio that capture sessions deliver into one movie file, each in its own track, placing every
/// frame and sample by when it was captured.
///
/// Its data outputs deliver to its own serial queue, and anything the writer isn't ready for is dropped from the file,
/// so recording never holds back the preview or the sound.
/// It also keeps the newest video frame, recording or not, for screenshots.
/// The file being written is also kept outside the queue, so its size and when it started can be read without waiting
/// on the queue, which takes a while to start or finish a file.
nonisolated final class MovieRecorder: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate,
  AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable
{
  /// Delivers the video session's frames, in the format the device already captures in.
  let videoOutput = AVCaptureVideoDataOutput()

  /// Delivers the audio session's samples.
  let audioOutput = AVCaptureAudioDataOutput()

  private let queue = DispatchQueue(label: "captiv.movie-recorder")
  private var writer: AVAssetWriter?
  private var videoReceiver: AVAssetWriterInput.SampleBufferReceiver?
  private var audioReceiver: AVAssetWriterInput.SampleBufferReceiver?
  private var videoClock: CMClock?
  private var audioClock: CMClock?

  /// The newest frame the video output delivered.
  private var latestFrame: CVPixelBuffer?

  /// When the file's timeline starts, set from the first frame or sample written.
  private var startTime: CMTime?

  /// The file being written, from asking to start until asking to stop.
  private struct File {
    let url: URL

    /// Whether writing it failed.
    var failed = false

    /// When its first frame or sample was captured, once one was written.
    var start: Date?
  }

  private let file = OSAllocatedUnfairLock<File?>(initialState: nil)

  override init() {
    super.init()
    videoOutput.videoSettings = [:]
    videoOutput.alwaysDiscardsLateVideoFrames = true
    videoOutput.setSampleBufferDelegate(self, queue: queue)
    audioOutput.setSampleBufferDelegate(self, queue: queue)
  }

  /// Starts writing a new movie at the given URL, making its folder if needed, with a video track for frames in the given format and an audio track
  /// for samples in the given format, leaving out either whose format is nil.
  /// The video is encoded at the given quality, from 0 for the smallest file to 1 for the most detail.
  ///
  /// Each clock is the one its session timestamps buffers with, so the tracks can be placed on one shared timeline.
  func start(
    url: URL,
    video: (format: CMFormatDescription, clock: CMClock)?,
    audio: (format: CMFormatDescription, clock: CMClock)?,
    quality: Double
  ) {
    file.withLock { $0 = File(url: url) }
    queue.async {
      try? FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mov) else {
        self.markFailed(url)
        return
      }
      if let video {
        let dimensions = CMVideoFormatDescriptionGetDimensions(video.format)
        let input = AVAssetWriterInput(
          mediaType: .video,
          outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: dimensions.width,
            AVVideoHeightKey: dimensions.height,
            AVVideoCompressionPropertiesKey: [AVVideoQualityKey: quality],
          ]
        )
        // Tells the writer the frames come live, so it doesn't hold video back waiting for audio to interleave.
        input.expectsMediaDataInRealTime = true
        self.videoReceiver = writer.inputReceiver(for: input)
        self.videoClock = video.clock
      }
      if let audio,
        let description = CMAudioFormatDescriptionGetStreamBasicDescription(audio.format)?.pointee
      {
        let settings: [String: Any] = [
          AVFormatIDKey: kAudioFormatMPEG4AAC,
          AVSampleRateKey: recordedSampleRate(capturedAt: description.mSampleRate),
          AVNumberOfChannelsKey: min(max(description.mChannelsPerFrame, 1), 2),
        ]
        // Creating an input with settings the writer refuses throws an exception Swift can't catch, so the recording
        // leaves the audio out instead.
        if writer.canApply(outputSettings: settings, forMediaType: .audio) {
          let input = AVAssetWriterInput(mediaType: .audio, outputSettings: settings)
          input.expectsMediaDataInRealTime = true
          self.audioReceiver = writer.inputReceiver(for: input)
          self.audioClock = audio.clock
        }
      }
      do {
        try writer.start()
        self.writer = writer
      } catch {
        self.reset()
        self.markFailed(url)
      }
    }
  }

  /// Stops writing, finishing the file, or removing it when nothing was written, along with its folder once that's
  /// left empty, then calls the given completion.
  func stop(completion: @escaping @Sendable () -> Void = {}) {
    file.withLock { $0 = nil }
    queue.async {
      guard let writer = self.writer else {
        completion()
        return
      }
      let wroteAnything = self.startTime != nil
      self.videoReceiver?.finish()
      self.audioReceiver?.finish()
      self.reset()
      if wroteAnything {
        writer.finishWriting(completionHandler: completion)
      } else {
        writer.cancelWriting()
        try? FileManager.default.removeItem(at: writer.outputURL)
        // Removes the folder only while it's empty, leaving it for any other file of the recording.
        rmdir(writer.outputURL.deletingLastPathComponent().path)
        completion()
      }
    }
  }

  /// Stops writing and waits a few seconds at most for the file to be finished, for when Captiv is about to quit.
  func stopAndWait() {
    let finished = DispatchSemaphore(value: 0)
    stop { finished.signal() }
    _ = finished.wait(timeout: .now() + 5)
  }

  /// The newest frame from the video session, or nil before one arrives after starting or after being forgotten.
  func latestVideoFrame() -> CVPixelBuffer? {
    queue.sync { latestFrame }
  }

  /// Forgets the newest video frame, for when it no longer comes from the playing video input.
  func forgetLatestVideoFrame() {
    queue.async { self.latestFrame = nil }
  }

  /// When the file's first frame or sample was captured, or nil before one was written or when not recording.
  func recordingStart() -> Date? {
    file.withLock { $0?.start }
  }

  /// The size of the file so far, in bytes, or nil when not recording or when writing failed.
  func recordedBytes() -> Int64? {
    guard let file = file.withLock({ $0 }), !file.failed else { return nil }
    let attributes = try? FileManager.default.attributesOfItem(atPath: file.url.path)
    return (attributes?[.size] as? NSNumber)?.int64Value ?? 0
  }

  /// Notes that writing the file at the given URL failed, unless it's no longer the one being written.
  private func markFailed(_ url: URL) {
    file.withLock { file in
      if file?.url == url {
        file?.failed = true
      }
    }
  }

  func captureOutput(
    _ output: AVCaptureOutput,
    didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    let isVideo = output === videoOutput
    if isVideo {
      latestFrame = sampleBuffer.imageBuffer
    }
    guard let writer else { return }
    guard writer.status == .writing else {
      if writer.status == .failed {
        markFailed(writer.outputURL)
      }
      return
    }
    guard let receiver = isVideo ? videoReceiver : audioReceiver,
      let clock = isVideo ? videoClock : audioClock,
      let buffer = Self.retimed(sampleBuffer, from: clock)?.buffer
    else { return }

    let time = buffer.presentationTimeStamp
    if startTime == nil {
      writer.startSession(atSourceTime: time)
      startTime = time
      markStarted(writer.outputURL, at: time)
    }
    guard let startTime, time >= startTime else { return }
    // Appends only when the writer is ready, so a frame it can't take yet is dropped rather than waited for.
    _ = try? receiver.appendImmediately(CMReadySampleBuffer(unsafeBuffer: buffer))
  }

  /// Notes when the file at the given URL started, from its first frame or sample's time on the host clock, unless it's
  /// no longer the one being written.
  ///
  /// The time is kept as a date, measured from now on the host clock, so starts of files from different sessions stay
  /// as far apart as they were on the host clock.
  private func markStarted(_ url: URL, at time: CMTime) {
    let elapsed = CMClockGetTime(CMClockGetHostTimeClock()) - time
    let start = Date(timeIntervalSinceNow: -elapsed.seconds)
    file.withLock { file in
      if file?.url == url {
        file?.start = start
      }
    }
  }

  private func reset() {
    writer = nil
    videoReceiver = nil
    audioReceiver = nil
    videoClock = nil
    audioClock = nil
    startTime = nil
  }

  /// A copy of the buffer, sharing its data, with its timestamps converted from the given clock to the host clock, which
  /// every session's clock can be converted to, so the video and audio share one timeline.
  private static func retimed(_ buffer: CMSampleBuffer, from clock: CMClock) -> RetimedBuffer? {
    let host = CMClockGetHostTimeClock()
    guard let timings = try? buffer.sampleTimingInfos() else { return nil }
    let converted = timings.map { timing in
      var timing = timing
      timing.presentationTimeStamp = CMSyncConvertTime(
        timing.presentationTimeStamp, from: clock, to: host)
      if timing.decodeTimeStamp.isValid {
        timing.decodeTimeStamp = CMSyncConvertTime(timing.decodeTimeStamp, from: clock, to: host)
      }
      return timing
    }
    return (try? CMSampleBuffer(copying: buffer, withNewTiming: converted)).map(RetimedBuffer.init)
  }
}

/// A retimed copy of a captured buffer, which only the recorder holds, so it can be handed to the writer even though
/// Swift can't tell it apart from the captured buffer it was copied from.
private nonisolated struct RetimedBuffer: @unchecked Sendable {
  let buffer: CMSampleBuffer
}
