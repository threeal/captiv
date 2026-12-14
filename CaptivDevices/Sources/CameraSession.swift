import AVFoundation
import AppKit
import CaptivKit

/// Shows a real camera in its own capture session, apart from ``CaptureSession``'s, filling the view it's shown in.
///
/// Every change to the session runs on one serial queue, since starting a session blocks until it's running.
public nonisolated final class CameraSession: CameraPlayback, VideoPreview, @unchecked Sendable {
  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "captiv.camera-session")
  private var input: AVCaptureDeviceInput?

  public init() {}

  public func play(cameraInputID: String?, modeID: String?) {
    queue.async {
      self.session.beginConfiguration()
      self.input = self.session.replaceInput(self.input, withDeviceID: cameraInputID)
      self.session.commitConfiguration()

      // Applied after committing, so the session's own format choice for a newly added input doesn't replace it.
      if let device = self.input?.device, let modeID {
        VideoModeDiscovery.apply(modeID: modeID, to: device)
      }

      self.session.run(while: self.input != nil)
    }
  }

  @MainActor public func makeView() -> NSView {
    PreviewLayerView(session: session, gravity: .resizeAspectFill)
  }
}
