import CoreGraphics
import Foundation
import Observation

/// Lists the screenshots, newest first, as a gallery: small thumbnails to pick from, and one viewed at its full size,
/// stepping to the one before or after it, and deleting any of them permanently after asking.
@Observable
public final class ScreenshotLibrary {
  /// How many pixels a thumbnail has on its longer side, enough for the largest one the gallery shows on a Retina
  /// display.
  public static let thumbnailPixelSize = 480

  /// The screenshots, newest first, as of the last ``refresh()``.
  public private(set) var screenshots: [Screenshot] = []

  /// The ID of the screenshot viewed at its full size, if any.
  public private(set) var viewedID: Screenshot.ID?

  /// How far the gallery is scrolled, so it scrolls back there after viewing one.
  public var scroll = GalleryScroll()

  /// Whether deleting a screenshot is being asked about.
  public var isConfirmingDeletion = false

  /// The ID of the screenshot last asked about deleting, if it wasn't deleted yet.
  public private(set) var pendingDeletionID: Screenshot.ID?

  /// The thumbnails loaded so far, so a thumbnail scrolled back into view shows at once.
  @ObservationIgnored private var thumbnails: [Screenshot.ID: CGImage] = [:]

  private let store: any ScreenshotStore
  private let now: () -> Date

  /// A library of the screenshots in the given store, telling the time by the given clock.
  public init(store: any ScreenshotStore, now: @escaping () -> Date = Date.init) {
    self.store = store
    self.now = now
  }

  /// The screenshots grouped by the day each was taken, newest first, as the given calendar tells it.
  public func days(calendar: Calendar = .autoupdatingCurrent) -> [GalleryDay<Screenshot>] {
    GalleryDay.days(of: screenshots, madeAt: \.takenAt, now: now(), calendar: calendar)
  }

  /// The screenshot viewed at its full size, if it's still listed.
  public var viewed: Screenshot? {
    viewedIndex.map { screenshots[$0] }
  }

  /// The screenshot listed before the viewed one, which is newer, if any.
  public var previous: Screenshot? {
    viewedIndex.flatMap { $0 > 0 ? screenshots[$0 - 1] : nil }
  }

  /// The screenshot listed after the viewed one, which is older, if any.
  public var next: Screenshot? {
    viewedIndex.flatMap { $0 + 1 < screenshots.count ? screenshots[$0 + 1] : nil }
  }

  private var viewedIndex: Int? {
    screenshots.firstIndex { $0.id == viewedID }
  }

  /// Lists the screenshots again, still viewing the viewed one only while it's listed.
  public func refresh() {
    screenshots = store.fileNames().compactMap(Screenshot.init(fileName:)).sorted {
      $0.takenAt > $1.takenAt
    }
    if viewed == nil {
      viewedID = nil
    }
  }

  /// Views the screenshot with the given ID at its full size.
  public func view(_ id: Screenshot.ID) {
    viewedID = id
  }

  /// Stops viewing a screenshot, going back to the thumbnails.
  public func closeViewer() {
    viewedID = nil
  }

  /// Views the screenshot listed before the viewed one, if any.
  public func showPrevious() {
    if let previous {
      viewedID = previous.id
    }
  }

  /// Views the screenshot listed after the viewed one, if any.
  public func showNext() {
    if let next {
      viewedID = next.id
    }
  }

  /// Asks whether to delete the screenshot with the given ID.
  public func confirmDeleting(_ id: Screenshot.ID) {
    pendingDeletionID = id
    isConfirmingDeletion = true
  }

  /// Asks whether to delete the viewed screenshot, while one is viewed.
  public func confirmDeletingViewed() {
    if let viewedID {
      confirmDeleting(viewedID)
    }
  }

  /// Deletes the screenshot last asked about permanently, then lists the screenshots again.
  ///
  /// When it was the one viewed, the one after it is viewed instead, or the one before it when it was the last, or
  /// none, going back to the thumbnails, when it was the only one.
  public func deletePending() {
    guard let id = pendingDeletionID else { return }
    pendingDeletionID = nil
    if viewedID == id {
      viewedID = (next ?? previous)?.id
    }
    store.delete(id)
    thumbnails[id] = nil
    refresh()
  }

  /// The thumbnail of the screenshot with the given ID, loading it unless it was loaded before, or nil when it can't be
  /// read.
  public func thumbnail(of id: Screenshot.ID) async -> CGImage? {
    if let thumbnail = thumbnails[id] {
      return thumbnail
    }
    let thumbnail = await store.thumbnail(of: id, maxPixelSize: Self.thumbnailPixelSize)
    thumbnails[id] = thumbnail
    return thumbnail
  }

  /// The thumbnail of the screenshot with the given ID if it was loaded before, to show while its full picture loads.
  public func loadedThumbnail(of id: Screenshot.ID) -> CGImage? {
    thumbnails[id]
  }

  /// The picture of the screenshot with the given ID at its full size, or nil when it can't be read.
  public func image(of id: Screenshot.ID) async -> CGImage? {
    await store.image(of: id)
  }
}
