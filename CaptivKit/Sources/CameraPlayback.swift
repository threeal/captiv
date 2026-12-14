/// Shows a camera through a ``VideoPreview`` on its own, apart from the inputs a ``CapturePlayback`` plays, so choosing
/// or losing it never interrupts them.
public protocol CameraPlayback {
  /// Shows the camera with the given ID, in the mode with the given ID if there is one, or stops showing any when the
  /// camera's ID is nil.
  func play(cameraInputID: String?, modeID: String?)
}

/// Shows no camera, whatever camera is given.
public struct BlankCameraPlayback: CameraPlayback {
  public init() {}

  public func play(cameraInputID: String?, modeID: String?) {}
}
