import AVFoundation
import CaptivKit

/// Lists the Mac's real inputs of one kind through AVFoundation, and reports when one connects or disconnects.
public struct CaptureInputDiscovery: CaptureInputProvider {
  /// Microphones, which include a capture card's audio.
  public static let audio = CaptureInputDiscovery(deviceTypes: [.microphone], mediaType: .audio)

  /// Built-in, external, and Continuity cameras, which include a capture card's video.
  public static let video = CaptureInputDiscovery(
    deviceTypes: [.builtInWideAngleCamera, .continuityCamera, .external],
    mediaType: .video
  )

  private let deviceTypes: [AVCaptureDevice.DeviceType]
  private let mediaType: AVMediaType

  public func inputs() -> [CaptureInput] {
    AVCaptureDevice.DiscoverySession(
      deviceTypes: deviceTypes,
      mediaType: mediaType,
      position: .unspecified
    )
    .devices.map { CaptureInput(id: $0.uniqueID, name: $0.localizedName) }
  }

  public func defaultInputID() -> String? {
    AVCaptureDevice.default(for: mediaType)?.uniqueID
  }

  public func changes() -> AsyncStream<Void> {
    AsyncStream { continuation in
      let center = NotificationCenter.default
      nonisolated(unsafe) let observers = [
        AVCaptureDevice.wasConnectedNotification,
        AVCaptureDevice.wasDisconnectedNotification,
      ]
      .map { name in
        center.addObserver(forName: name, object: nil, queue: nil) { _ in continuation.yield() }
      }
      continuation.onTermination = { _ in
        for observer in observers {
          center.removeObserver(observer)
        }
      }
    }
  }
}
