import AVFoundation
import AppKit

/// A view whose layer shows a capture session's video, scaled to the view by the given gravity.
final class PreviewLayerView: NSView {
  let previewLayer: AVCaptureVideoPreviewLayer

  init(session: AVCaptureSession, gravity: AVLayerVideoGravity) {
    previewLayer = AVCaptureVideoPreviewLayer(session: session)
    super.init(frame: .zero)
    previewLayer.videoGravity = gravity
    layer = previewLayer
    wantsLayer = true
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) isn't supported")
  }
}
