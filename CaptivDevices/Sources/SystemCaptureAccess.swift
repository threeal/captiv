import AVFoundation
import CaptivKit

/// Asks macOS for camera or microphone access, showing its prompt the first time.
public struct SystemCaptureAccess: CaptureAccess {
  public static let camera = SystemCaptureAccess(mediaType: .video)
  public static let microphone = SystemCaptureAccess(mediaType: .audio)

  private let mediaType: AVMediaType

  public func currentAccess() -> Bool? {
    switch AVCaptureDevice.authorizationStatus(for: mediaType) {
    case .authorized: true
    case .notDetermined: nil
    default: false
    }
  }

  public func requestAccess() async -> Bool {
    await AVCaptureDevice.requestAccess(for: mediaType)
  }
}
