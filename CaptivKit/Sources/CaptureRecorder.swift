/// Records the playing inputs into a file.
public protocol CaptureRecorder {
  /// Starts recording the playing inputs into a new file.
  func startRecording()

  /// Stops recording, leaving a complete file.
  func stopRecording()

  /// The size of the recording so far, in bytes, or nil once it has ended on its own, such as after failing to write.
  func recordedBytes() -> Int64?
}

/// Records nothing, reporting an empty recording until stopped.
public struct InertRecorder: CaptureRecorder {
  public init() {}

  public func startRecording() {}

  public func stopRecording() {}

  public func recordedBytes() -> Int64? {
    0
  }
}
