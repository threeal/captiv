import AVFoundation
import CaptivKit

/// Asks macOS for microphone access, showing its prompt the first time.
public struct SystemMicrophoneAccess: MicrophoneAccess {
  public init() {}

  public func requestAccess() async -> Bool {
    await AVCaptureDevice.requestAccess(for: .audio)
  }
}
