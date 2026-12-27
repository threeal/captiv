import CaptivKit
import Foundation

/// Keeps a recording's info as `recording.json` in the recording's folder under the Movies folder, next to its files.
public struct MoviesRecordingInfoSaver: RecordingInfoSaver {
  public init() {}

  public func save(_ info: RecordingInfo, inFolder path: String) {
    let url = userFileURL(in: "Movies", named: "\(path)/recording.json")
    guard let data = try? info.jsonData() else { return }
    try? FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? data.write(to: url, options: .atomic)
  }
}
