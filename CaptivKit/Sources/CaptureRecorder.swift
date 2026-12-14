/// Records what plays into a file.
public protocol CaptureRecorder {
  /// Starts recording what plays into a new file with the given name, without its extension, with the video at the given
  /// quality, from 0 for the smallest file to 1 for the most detail.
  func startRecording(named name: String, quality: Double)

  /// Stops recording, leaving a complete file.
  func stopRecording()

  /// The size of the recording so far, in bytes, or nil once it has ended on its own, such as after failing to write.
  func recordedBytes() -> Int64?
}

/// Records nothing, reporting an empty recording until stopped.
public struct InertRecorder: CaptureRecorder {
  public init() {}

  public func startRecording(named name: String, quality: Double) {}

  public func stopRecording() {}

  public func recordedBytes() -> Int64? {
    0
  }
}
