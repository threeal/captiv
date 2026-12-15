import Foundation

/// A file with the given name in the given folder of the user's home, such as Movies.
///
/// The real folder is found through the user's home directory, since the sandbox points the usual lookup at Captiv's own
/// container.
nonisolated func userFileURL(in folder: String, named name: String) -> URL {
  let home =
    getpwuid(getuid()).map { URL(fileURLWithPath: String(cString: $0.pointee.pw_dir)) }
    ?? FileManager.default.homeDirectoryForCurrentUser
  return home.appending(path: "\(folder)/\(name)")
}
