/// Shows a camera through a ``VideoPreview`` and captures a microphone without playing it, on their own, apart from the
/// inputs a ``CapturePlayback`` plays, so choosing or losing either never interrupts them.
public protocol PlayerPlayback {
  /// Shows the camera with the given ID, in the mode with the given ID if there is one, and captures the microphone with
  /// the given ID, leaving out either whose ID is nil, or stops both when both are.
  func play(cameraInputID: String?, modeID: String?, microphoneInputID: String?)
}

/// Shows no camera and captures no microphone, whatever is given.
public struct BlankPlayerPlayback: PlayerPlayback {
  public init() {}

  public func play(cameraInputID: String?, modeID: String?, microphoneInputID: String?) {}
}
