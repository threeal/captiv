/// Shows a camera through a ``VideoPreview`` and captures a microphone without playing it, on their own, apart from the
/// inputs a ``CapturePlayback`` plays, so choosing or losing either never interrupts them.
public protocol PlayerPlayback {
  /// Shows the camera with the given ID and captures the microphone with the given ID, each in the mode with its given
  /// mode ID if there is one, leaving out either whose ID is nil, or stops both when both are.
  func play(
    cameraInputID: String?, cameraModeID: String?, microphoneInputID: String?,
    microphoneModeID: String?)

  /// Flips the camera's preview horizontally like a mirror, or shows it as the camera sees it, without changing what's
  /// recorded.
  func mirrorPreview(_ mirrored: Bool)
}

/// Shows no camera and captures no microphone, whatever is given.
public struct BlankPlayerPlayback: PlayerPlayback {
  public init() {}

  public func play(
    cameraInputID: String?, cameraModeID: String?, microphoneInputID: String?,
    microphoneModeID: String?
  ) {}

  public func mirrorPreview(_ mirrored: Bool) {}
}
