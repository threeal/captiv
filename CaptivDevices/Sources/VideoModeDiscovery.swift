import AVFoundation
import CaptivKit

/// Lists the modes of the Mac's real video inputs: each frame rate range of each of their formats.
///
/// A mode's ID is the index of its format in the device's formats, then a slash, then the index of its frame rate
/// range in that format's ranges, such as "9/0".
public struct VideoModeDiscovery: VideoModeProvider {
  public init() {}

  public func modes(ofInputID inputID: String) -> [VideoMode] {
    guard let device = AVCaptureDevice(uniqueID: inputID) else { return [] }
    return device.formats.enumerated().flatMap { formatIndex, format in
      let dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
      let encoding = Self.encodingName(of: format.formatDescription.mediaSubType)
      return format.videoSupportedFrameRateRanges.enumerated().map { rangeIndex, range in
        VideoMode(
          id: "\(formatIndex)/\(rangeIndex)",
          encoding: encoding,
          width: Int(dimensions.width),
          height: Int(dimensions.height),
          frameRate: range.maxFrameRate
        )
      }
    }
  }

  /// The active format's frame rate range closest to the active frame duration, since a device may report a duration
  /// that's only nearly its range's, such as 0.0666666 seconds for 15 fps.
  public func activeModeID(ofInputID inputID: String) -> String? {
    guard let device = AVCaptureDevice(uniqueID: inputID),
      let formatIndex = device.formats.firstIndex(of: device.activeFormat)
    else { return nil }
    let active = device.activeVideoMinFrameDuration.seconds
    let ranges = device.activeFormat.videoSupportedFrameRateRanges
    guard
      let rangeIndex = ranges.indices.min(by: {
        abs(ranges[$0].minFrameDuration.seconds - active)
          < abs(ranges[$1].minFrameDuration.seconds - active)
      })
    else { return nil }
    return "\(formatIndex)/\(rangeIndex)"
  }

  /// Puts the device in the mode with the given ID, if it's one of its modes.
  nonisolated static func apply(modeID: String, to device: AVCaptureDevice) {
    let indices = modeID.split(separator: "/").compactMap { Int($0) }
    guard indices.count == 2, device.formats.indices.contains(indices[0]) else { return }
    let format = device.formats[indices[0]]
    let ranges = format.videoSupportedFrameRateRanges
    guard ranges.indices.contains(indices[1]), (try? device.lockForConfiguration()) != nil else {
      return
    }
    device.activeFormat = format
    device.activeVideoMinFrameDuration = ranges[indices[1]].minFrameDuration
    device.activeVideoMaxFrameDuration = ranges[indices[1]].minFrameDuration
    device.unlockForConfiguration()
  }

  /// A readable name for a video encoding, or its four-character code when it has none here.
  private static func encodingName(of subtype: CMFormatDescription.MediaSubType) -> String {
    switch subtype {
    case .init(string: "420v"): "YUV 4:2:0"
    case .init(string: "420f"): "YUV 4:2:0 full range"
    case .init(string: "2vuy"), .init(string: "yuvs"): "YUV 4:2:2"
    case .init(string: "jpeg"), .init(string: "dmb1"): "MJPEG"
    case .h264: "H.264"
    case .hevc: "HEVC"
    default: "\(subtype)".trimmingCharacters(in: CharacterSet(charactersIn: "'"))
    }
  }
}
