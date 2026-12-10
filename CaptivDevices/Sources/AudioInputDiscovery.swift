import AVFoundation
import CaptivKit

/// Lists the Mac's real audio inputs through AVFoundation.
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
}
