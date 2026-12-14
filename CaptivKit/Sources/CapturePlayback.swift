/// Plays an audio input through the Mac's output and shows a video input through a ``VideoPreview``.
public protocol CapturePlayback {
  /// Plays the inputs with the given IDs, each in the mode with the given ID if there is one, leaving out either kind
  /// when its input ID is nil, or stops everything when both are.
  func play(
    audioInputID: String?, audioModeID: String?, videoInputID: String?, videoModeID: String?)
}

/// Plays nothing, whatever inputs are given.
public struct SilentCapturePlayback: CapturePlayback {
  public init() {}

  public func play(
    audioInputID: String?, audioModeID: String?, videoInputID: String?, videoModeID: String?
  ) {}
}
