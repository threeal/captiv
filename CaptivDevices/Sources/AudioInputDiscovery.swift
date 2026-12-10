import AVFoundation
import CaptivKit

/// Lists the Mac's real audio inputs through AVFoundation, and reports when one connects or disconnects.
public struct AudioInputDiscovery: AudioInputProvider {
  public init() {}

  public func inputs() -> [AudioInput] {
    AVCaptureDevice.DiscoverySession(
      deviceTypes: [.microphone],
      mediaType: .audio,
      position: .unspecified
    )
    .devices.map { AudioInput(id: $0.uniqueID, name: $0.localizedName) }
  }

  public func defaultInputID() -> String? {
    AVCaptureDevice.default(for: .audio)?.uniqueID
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
