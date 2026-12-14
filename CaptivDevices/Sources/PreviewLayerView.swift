import AVFoundation
import AppKit

/// A view whose layer shows a capture session's video, scaled to the view by the given gravity.
final class PreviewLayerView: NSView {
  init(session: AVCaptureSession, gravity: AVLayerVideoGravity) {
    super.init(frame: .zero)
    let previewLayer = AVCaptureVideoPreviewLayer(session: session)
    previewLayer.videoGravity = gravity
    layer = previewLayer
    wantsLayer = true
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) isn't supported")
  }
}
