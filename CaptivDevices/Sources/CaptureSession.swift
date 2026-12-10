import AVFoundation
import CaptivKit

/// Captures from a real audio input, plays it through the Mac's default output, and reports its level.
///
/// Every change to the session runs on its own serial queue, since starting a session blocks until it's running.
public nonisolated final class CaptureSession: AudioPlayback, AudioLevelSource, @unchecked Sendable
{
  private let session = AVCaptureSession()
  private let preview = AVCaptureAudioPreviewOutput()
  private let queue = DispatchQueue(label: "captiv.capture-session")
  private var audioInput: AVCaptureDeviceInput?

  public init() {
    preview.volume = 1
    if session.canAddOutput(preview) {
      session.addOutput(preview)
    }
  }

  public func play(inputID: String?) {
    AVCaptureDevice.requestAccess(for: .audio) { _ in
      self.queue.async { self.switchAudioInput(to: inputID) }
    }
  }

  public func level() -> Float? {
    preview.connections.first?.audioChannels.map(\.averagePowerLevel).max()
  }

  private func switchAudioInput(to inputID: String?) {
    session.beginConfiguration()
    if let audioInput {
      session.removeInput(audioInput)
      self.audioInput = nil
    }
    if let inputID,
      let device = AVCaptureDevice(uniqueID: inputID),
      let input = try? AVCaptureDeviceInput(device: device),
      session.canAddInput(input)
    {
      session.addInput(input)
      audioInput = input
    }
    session.commitConfiguration()

    if audioInput == nil {
      session.stopRunning()
    } else if !session.isRunning {
      session.startRunning()
    }
  }
}
