import AVFoundation
import AppKit
import CaptivKit

/// Captures from a real audio and video input, plays the audio through the Mac's default output, shows the video, and reports the audio's level.
///
/// The video and audio are captured in separate sessions, each started and stopped on its own, so the picture shows
/// as soon as it arrives instead of being held back to match the sound, which arrives later.
/// Every change to the sessions runs on one serial queue, since starting a session blocks until it's running.
public nonisolated final class CaptureSession: CapturePlayback, VideoPreview, AudioLevelSource,
  @unchecked Sendable
{
  private let videoSession = AVCaptureSession()
  private let audioSession = AVCaptureSession()
  private let audioPreview = AVCaptureAudioPreviewOutput()
  private let queue = DispatchQueue(label: "captiv.capture-session")
  private var audioInput: AVCaptureDeviceInput?
  private var videoInput: AVCaptureDeviceInput?

  public init() {
    audioPreview.volume = 1
    if audioSession.canAddOutput(audioPreview) {
      audioSession.addOutput(audioPreview)
    }
  }

  public func play(audioInputID: String?, videoInputID: String?, videoModeID: String?) {
    queue.async {
      self.switchVideoInput(to: videoInputID, modeID: videoModeID)
      self.switchAudioInput(to: audioInputID)
    }
  }

  @MainActor public func makeView() -> NSView {
    PreviewLayerView(session: videoSession)
  }

  public func level() -> Float? {
    audioPreview.connections.first?.audioChannels.map(\.averagePowerLevel).max()
  }

  private func switchVideoInput(to deviceID: String?, modeID: String?) {
    videoSession.beginConfiguration()
    videoInput = replaceInput(videoInput, withDeviceID: deviceID, in: videoSession)
    videoSession.commitConfiguration()

    // Applied after committing, so the session's own format choice for a newly added input doesn't replace it.
    if let device = videoInput?.device, let modeID {
      VideoModeDiscovery.apply(modeID: modeID, to: device)
    }

    run(videoSession, while: videoInput != nil)
  }

  private func switchAudioInput(to deviceID: String?) {
    audioSession.beginConfiguration()
    audioInput = replaceInput(audioInput, withDeviceID: deviceID, in: audioSession)
    audioSession.commitConfiguration()
    run(audioSession, while: audioInput != nil)
  }

  /// Starts the session if it should run and isn't running, or stops it if it shouldn't.
  private func run(_ session: AVCaptureSession, while shouldRun: Bool) {
    if !shouldRun {
      session.stopRunning()
    } else if !session.isRunning {
      session.startRunning()
    }
  }

  /// Keeps the given input when it's already for the device with the given ID, or otherwise removes it from the session
  /// and adds one for that device, if there's one it can add.
  private func replaceInput(
    _ input: AVCaptureDeviceInput?,
    withDeviceID deviceID: String?,
    in session: AVCaptureSession
  ) -> AVCaptureDeviceInput? {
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
