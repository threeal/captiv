import AVFoundation
import AppKit
import CaptivKit

/// Captures from a real audio and video input, plays the audio through the Mac's default output, shows the video, and reports the audio's level.
///
/// Every change to the session runs on its own serial queue, since starting a session blocks until it's running.
public nonisolated final class CaptureSession: CapturePlayback, VideoPreview, AudioLevelSource,
  @unchecked Sendable
{
  private let session = AVCaptureSession()
  private let audioPreview = AVCaptureAudioPreviewOutput()
  private let queue = DispatchQueue(label: "captiv.capture-session")
  private var audioInput: AVCaptureDeviceInput?
  private var videoInput: AVCaptureDeviceInput?

  public init() {
    audioPreview.volume = 1
    if session.canAddOutput(audioPreview) {
      session.addOutput(audioPreview)
    }
  }

  public func play(audioInputID: String?, videoInputID: String?, videoModeID: String?) {
    queue.async {
      self.switchInputs(audioID: audioInputID, videoID: videoInputID, videoModeID: videoModeID)
    }
  }

  @MainActor public func makeView() -> NSView {
    PreviewLayerView(session: session)
  }

  public func level() -> Float? {
    audioPreview.connections.first?.audioChannels.map(\.averagePowerLevel).max()
  }

  private func switchInputs(audioID: String?, videoID: String?, videoModeID: String?) {
    session.beginConfiguration()
    audioInput = replaceInput(audioInput, withDeviceID: audioID)
    videoInput = replaceInput(videoInput, withDeviceID: videoID)
    session.commitConfiguration()

    // Applied after committing, so the session's own format choice for a newly added input doesn't replace it.
    if let device = videoInput?.device, let videoModeID {
      VideoModeDiscovery.apply(modeID: videoModeID, to: device)
    }

    if audioInput == nil && videoInput == nil {
      session.stopRunning()
    } else if !session.isRunning {
      session.startRunning()
    }
  }

  /// Keeps the given input when it's already for the device with the given ID, or otherwise removes it from the session
  /// and adds one for that device, if there's one it can add.
  private func replaceInput(_ input: AVCaptureDeviceInput?, withDeviceID deviceID: String?)
    -> AVCaptureDeviceInput?
  {
    if let input, input.device.uniqueID == deviceID {
      return input
    }
    if let input {
      session.removeInput(input)
    }
    guard let deviceID,
      let device = AVCaptureDevice(uniqueID: deviceID),
      let newInput = try? AVCaptureDeviceInput(device: device),
      session.canAddInput(newInput)
    else { return nil }
    session.addInput(newInput)
    return newInput
  }
}

/// A view whose layer shows a capture session's video, scaled to fit with black bars where the shapes differ.
private final class PreviewLayerView: NSView {
  init(session: AVCaptureSession) {
    super.init(frame: .zero)
    let previewLayer = AVCaptureVideoPreviewLayer(session: session)
    previewLayer.videoGravity = .resizeAspect
    layer = previewLayer
    wantsLayer = true
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) isn't supported")
  }
}
