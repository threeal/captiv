import CoreGraphics
import Foundation
import Observation

/// What a recording's thumbnail shows, once loaded.
public struct RecordingPreview {
  /// How long the recording plays, in seconds, or nil when none of its movies can be read.
  public let length: TimeInterval?

  /// A frame from its console's movie, or from its player's when it has no console, or nil when that movie has no
  /// picture or can't be read.
  public let frame: CGImage?

  /// How many bytes its movies take, adding up those whose size can be read, or nil when none can.
  public let size: Int64?
}

/// Lists the recordings, newest first, as a gallery: thumbnails to pick one from to play in Captiv, or to delete
/// permanently after asking.
@Observable
public final class RecordingLibrary {
  /// How many pixels a thumbnail has on its longer side, enough for the largest one the gallery shows on a Retina
  /// display.
  public static let thumbnailPixelSize = 480

  /// How many seconds into a movie its thumbnail's frame is taken, past the first frames, which are often black while
  /// capture starts, or halfway into a shorter movie.
  public static let frameTime: TimeInterval = 1

  /// The recordings, newest first, as of the last ``refresh()``.
  public private(set) var recordings: [Recording] = []

  /// Whether deleting a recording is being asked about.
  public var isConfirmingDeletion = false

  /// The ID of the recording last asked about deleting, if it wasn't deleted yet.
  public private(set) var pendingDeletionID: Recording.ID?

  /// The player of the recording being played, if any.
  public private(set) var player: RecordingPlayer?

  /// The previews loaded so far, so a thumbnail scrolled back into view shows at once.
  @ObservationIgnored private var previews: [Recording.ID: RecordingPreview] = [:]

  private let store: any RecordingStore
  private let playback: any RecordingPlayback
  private let now: () -> Date

  /// A library of the recordings in the given store, played through the given playback, telling the time by the given
  /// clock.
  public init(
    store: any RecordingStore, playback: any RecordingPlayback,
    now: @escaping () -> Date = Date.init
  ) {
    self.store = store
    self.playback = playback
    self.now = now
  }

  /// The recordings grouped by the day each started, newest first, as the given calendar tells it.
  public func days(calendar: Calendar = .autoupdatingCurrent) -> [GalleryDay<Recording>] {
    GalleryDay.days(of: recordings, madeAt: \.info.startedAt, now: now(), calendar: calendar)
  }

  /// Lists the recordings again.
  public func refresh() {
    recordings = store.folders().compactMap(Recording.init(folder:)).sorted {
      $0.info.startedAt > $1.info.startedAt
    }
  }

  /// Plays the recording with the given ID in Captiv, while it's listed.
  public func play(_ id: Recording.ID) {
    guard let recording = recording(id) else { return }
    player = RecordingPlayer(recording: recording, playback: playback, now: now)
  }

  /// Stops playing the recording being played, going back to the thumbnails.
  public func closePlayer() {
    player?.stop()
    player = nil
  }

  /// Asks whether to delete the recording with the given ID.
  public func confirmDeleting(_ id: Recording.ID) {
    pendingDeletionID = id
    isConfirmingDeletion = true
  }

  /// Deletes the recording last asked about permanently, then lists the recordings again.
  public func deletePending() {
    guard let id = pendingDeletionID else { return }
    pendingDeletionID = nil
    store.delete(folder: id)
    previews[id] = nil
    refresh()
  }

  /// The preview of the recording with the given ID, loading it unless it was loaded before, or nil when it isn't
  /// listed.
  public func preview(of id: Recording.ID) async -> RecordingPreview? {
    if let preview = previews[id] {
      return preview
    }
    guard let recording = recording(id) else { return nil }
    let consoleDuration = await duration(ofMovieAt: recording.consolePath)
    let playerDuration = await duration(ofMovieAt: recording.playerPath)
    var frame: CGImage?
    if let path = recording.consolePath, let duration = consoleDuration {
      frame = await self.frame(ofMovieAt: path, lasting: duration)
    } else if let path = recording.playerPath, let duration = playerDuration {
      frame = await self.frame(ofMovieAt: path, lasting: duration)
    }
    var length: TimeInterval?
    if consoleDuration != nil || playerDuration != nil {
      let movies = LoadedMovies(
        console: consoleDuration.map {
          LoadedMovie(duration: $0, aspectRatio: nil, hasSound: false)
        },
        player: playerDuration.map { LoadedMovie(duration: $0, aspectRatio: nil, hasSound: false) })
      length = RecordingTimeline(info: recording.info, movies: movies).length
    }
    let sizes = [
      await size(ofMovieAt: recording.consolePath), await size(ofMovieAt: recording.playerPath),
    ].compactMap(\.self)
    let preview = RecordingPreview(
      length: length, frame: frame, size: sizes.isEmpty ? nil : sizes.reduce(0, +))
    previews[id] = preview
    return preview
  }

  private func recording(_ id: Recording.ID) -> Recording? {
    recordings.first { $0.id == id }
  }

  private func duration(ofMovieAt path: String?) async -> TimeInterval? {
    guard let path else { return nil }
    return await store.duration(ofMovieAt: path)
  }

  private func size(ofMovieAt path: String?) async -> Int64? {
    guard let path else { return nil }
    return await store.size(ofFileAt: path)
  }

  private func frame(ofMovieAt path: String, lasting duration: TimeInterval) async -> CGImage? {
    await store.frame(
      ofMovieAt: path, at: min(Self.frameTime, duration / 2), maxPixelSize: Self.thumbnailPixelSize)
  }
}
