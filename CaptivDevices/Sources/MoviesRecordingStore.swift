import AppKit
import CaptivKit

/// Finds the recordings' folders in the Movies folder, opens their files in other apps, shows them in Finder, and
/// deletes them.
public struct MoviesRecordingStore: RecordingStore {
  public init() {}

  public func folders() -> [RecordingFolder] {
    let fileManager = FileManager.default
    let keys: Set<URLResourceKey> = [.isDirectoryKey, .creationDateKey]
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
        info: try? Data(contentsOf: url.appending(path: RecordingInfo.fileName)),
        created: values.creationDate ?? .distantPast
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

  private func folderURL(_ name: String) -> URL {
    userFileURL(in: "Movies", named: "\(recordingsFolder)/\(name)")
  }
}
