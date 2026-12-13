import AVFoundation
import CaptivKit

/// Lists the modes of the Mac's real audio inputs: each of their formats.
///
/// A mode's ID is the index of its format in the device's formats, such as "2".
public struct AudioModeDiscovery: AudioModeProvider {
  public init() {}

  public func modes(ofInputID inputID: String) -> [AudioMode] {
    guard let device = AVCaptureDevice(uniqueID: inputID) else { return [] }
    return device.formats.enumerated().compactMap { index, format in
      guard let description = format.formatDescription.audioStreamBasicDescription else {
        return nil
      }
      return AudioMode(
        id: "\(index)",
        sampleRate: description.mSampleRate,
        channelCount: Int(description.mChannelsPerFrame),
        bitDepth: Int(description.mBitsPerChannel)
      )
    }
  }

  public func activeModeID(ofInputID inputID: String) -> String? {
    guard let device = AVCaptureDevice(uniqueID: inputID),
      let index = device.formats.firstIndex(of: device.activeFormat)
    else { return nil }
    return "\(index)"
  }

  /// Puts the device in the mode with the given ID, if it's one of its modes.
  nonisolated static func apply(modeID: String, to device: AVCaptureDevice) {
    guard let index = Int(modeID), device.formats.indices.contains(index),
      device.activeFormat != device.formats[index],
      (try? device.lockForConfiguration()) != nil
    else { return }
    device.activeFormat = device.formats[index]
    device.unlockForConfiguration()
  }
}
