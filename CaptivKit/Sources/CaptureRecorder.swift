import Foundation

/// Records what plays into a file.
public protocol CaptureRecorder {
  /// Starts recording what plays into a new file at the given path among the recordings, without its extension, making
  /// any folder it needs, with the video at the given quality, from 0 for the smallest file to 1 for the most detail.
  func startRecording(at path: String, quality: Double)

  /// Stops recording, leaving a complete file.
  func stopRecording()

  /// The size of the recording so far, in bytes, or nil once it has ended on its own, such as after failing to write.
  func recordedBytes() -> Int64?

  /// When the recording's first frame or sample was captured, or nil before one was, or when not recording.
  func recordingStart() -> Date?
}

/// Records nothing, reporting an empty recording that never starts until stopped.
public struct InertRecorder: CaptureRecorder {
  public init() {}

  public func startRecording(at path: String, quality: Double) {}

  public func stopRecording() {}

  public func recordedBytes() -> Int64? {
    0
  }

  public func recordingStart() -> Date? {
    nil
  }
}
