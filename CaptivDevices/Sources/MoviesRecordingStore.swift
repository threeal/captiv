import AVFoundation
import AppKit
import CaptivKit

/// Finds the recordings' folders in the Movies folder, reads their movies' lengths and frames away from the main thread,
/// opens their files in other apps, shows them in Finder, and deletes them.
public struct MoviesRecordingStore: RecordingStore {
  public init() {}

  public func folders() -> [RecordingFolder] {
    let fileManager = FileManager.default
    let keys: Set<URLResourceKey> = [.isDirectoryKey]
    let urls =
      (try? fileManager.contentsOfDirectory(
        at: userFileURL(in: "Movies", named: recordingsFolder),
        includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)) ?? []
    return urls.compactMap { url in
      guard let values = try? url.resourceValues(forKeys: keys), values.isDirectory == true else {
        return nil
      }
      return RecordingFolder(
        name: url.lastPathComponent,
        fileNames: Set((try? fileManager.contentsOfDirectory(atPath: url.path)) ?? []),
        info: try? Data(contentsOf: url.appending(path: RecordingInfo.fileName))
      )
    }
  }

  public func open(_ fileNames: [String], inFolder name: String) {
    let folder = folderURL(name)
    for fileName in fileNames {
      NSWorkspace.shared.open(folder.appending(path: fileName))
    }
  }

  public func reveal(folder name: String) {
    NSWorkspace.shared.activateFileViewerSelecting([folderURL(name)])
  }

  public func delete(folder name: String) {
    try? FileManager.default.removeItem(at: folderURL(name))
  }

  @concurrent public func duration(ofMovieAt path: String) async -> TimeInterval? {
    let asset = AVURLAsset(url: userFileURL(in: "Movies", named: path))
    return try? await asset.load(.duration).seconds
  }

  /// Decodes the frame nearest the given time rather than the exact one, which may lie well past a keyframe.
  @concurrent public func frame(ofMovieAt path: String, at time: TimeInterval, maxPixelSize: Int)
    async -> CGImage?
  {
    let generator = AVAssetImageGenerator(
      asset: AVURLAsset(url: userFileURL(in: "Movies", named: path)))
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
    generator.requestedTimeToleranceBefore = CMTime(seconds: time, preferredTimescale: 600)
    generator.requestedTimeToleranceAfter = CMTime(seconds: 1, preferredTimescale: 600)
    return try? await generator.image(at: CMTime(seconds: time, preferredTimescale: 600)).image
  }

  private func folderURL(_ name: String) -> URL {
    userFileURL(in: "Movies", named: "\(recordingsFolder)/\(name)")
  }
}
