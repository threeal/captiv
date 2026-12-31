import CoreGraphics
import Foundation
import Observation

/// What a recording's thumbnail shows of one of its movies, once read.
public struct MoviePreview {
  /// A frame from the movie, or nil when it has no picture.
  public let frame: CGImage?

  /// Whether the movie has sound.
  public let hasSound: Bool

  /// The shape of its picture, its width over its height, or nil when it has none.
  var aspectRatio: Double? {
    frame.map { Double($0.width) / Double($0.height) }
  }
}

/// What a recording's thumbnail shows, once loaded: a still of the recording as it plays, with the player's camera in
/// its box over the console's picture.
public struct RecordingPreview {
  /// The shape taken for the console's picture when it isn't there.
  public static let emptyPictureAspectRatio = 16.0 / 9.0

  /// How long the recording plays, in seconds, or nil when none of its movies can be read.
  public let length: TimeInterval?

  /// What it shows of its console's movie, or nil when it has none or it can't be read.
  public let console: MoviePreview?

  /// What it shows of its player's movie, or nil when it has none or it can't be read.
  public let player: MoviePreview?

  /// How the camera showed as the recording started, or at the standard spot unmirrored when its info doesn't say.
  public let camera: RecordingInfo.Camera

  /// How many bytes its movies take, adding up those whose size can be read, or nil when none can.
  public let size: Int64?

  /// Where the box of the given frame of the player's camera goes on a thumbnail of the given size, placed on the
  /// console's picture as the camera was and keeping the frame's shape, taking the console's picture to be 16:9 when it
  /// isn't there.
  public func cameraFrame(of frame: CGImage, in size: CGSize) -> CGRect {
    let picture = CameraPlacement.pictureFrame(
      aspectRatio: console?.aspectRatio ?? Self.emptyPictureAspectRatio, in: size)
    return camera.placement.frame(
      in: picture, aspectRatio: Double(frame.width) / Double(frame.height))
  }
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

  /// How far the gallery is scrolled, so it scrolls back there after playing one.
  public var scroll = GalleryScroll()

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
  private let preferences: any PlaybackPreferences
  private let now: () -> Date

  /// A library of the recordings in the given store, played through the given playback as the given preferences keep,
  /// telling the time by the given clock.
  public init(
    store: any RecordingStore, playback: any RecordingPlayback,
    preferences: any PlaybackPreferences = InMemoryPlaybackPreferences(),
    now: @escaping () -> Date = Date.init
  ) {
    self.store = store
    self.playback = playback
    self.preferences = preferences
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
    player = RecordingPlayer(
      recording: recording, playback: playback, preferences: preferences, now: now)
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
    let console = await movie(at: recording.consolePath)
    let player = await movie(at: recording.playerPath)
    var length: TimeInterval?
    if console != nil || player != nil {
      let movies = LoadedMovies(
        console: console.map {
          LoadedMovie(duration: $0.duration, aspectRatio: nil, hasSound: $0.preview.hasSound)
        },
        player: player.map {
          LoadedMovie(duration: $0.duration, aspectRatio: nil, hasSound: $0.preview.hasSound)
        })
      length = RecordingTimeline(info: recording.info, movies: movies).length
    }
    let sizes = [
      await size(ofMovieAt: recording.consolePath), await size(ofMovieAt: recording.playerPath),
    ].compactMap(\.self)
    let preview = RecordingPreview(
      length: length, console: console?.preview, player: player?.preview,
      camera: recording.info.player?.camera
        ?? RecordingInfo.Camera(placement: .standard, mirrored: false),
      size: sizes.isEmpty ? nil : sizes.reduce(0, +))
    previews[id] = preview
    return preview
  }

  private func recording(_ id: Recording.ID) -> Recording? {
    recordings.first { $0.id == id }
  }

  private func size(ofMovieAt path: String?) async -> Int64? {
    guard let path else { return nil }
    return await store.size(ofFileAt: path)
  }

  /// How long the movie at the given path plays and what its thumbnail shows of it, or nil when there's no movie or it
  /// can't be read.
  private func movie(at path: String?) async -> (duration: TimeInterval, preview: MoviePreview)? {
    guard let path, let duration = await store.duration(ofMovieAt: path) else { return nil }
    let frame = await store.frame(
      ofMovieAt: path, at: min(Self.frameTime, duration / 2), maxPixelSize: Self.thumbnailPixelSize)
    let hasSound = await store.hasSound(movieAt: path)
    return (duration, MoviePreview(frame: frame, hasSound: hasSound))
  }
}
