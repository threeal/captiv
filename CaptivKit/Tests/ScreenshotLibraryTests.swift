import Foundation
import Testing

@testable import CaptivKit

/// A library of screenshots taken on three days, listed and newest first.
private func makeLibrary(
  _ store: FakeScreenshotStore = FakeScreenshotStore()
) -> ScreenshotLibrary {
  store.list += [
    "2026-12-12-20-41-52-336.png",
    "2026-12-13-21-05-30-120.png",
    "2026-12-11-08-00-00-000.png",
  ]
  let library = ScreenshotLibrary(store: store)
  library.refresh()
  return library
}

private let newest = "2026-12-13-21-05-30-120.png"
private let middle = "2026-12-12-20-41-52-336.png"
private let oldest = "2026-12-11-08-00-00-000.png"

@Test func screenshotTakesItsTimeFromItsFileName() throws {
  let screenshot = try #require(Screenshot(fileName: newest))
  #expect(screenshot.id == newest)
  #expect(screenshotPath(at: screenshot.takenAt) == "Captiv/2026-12-13-21-05-30-120.png")
}

@Test(arguments: [
  "2026-12-13-21-05-30-120.jpg", "captiv-2026-12-13-21-05-30-120.png", "renamed.png",
  "2026-12-13.png", "notes.txt",
])
func fileNotNamedLikeAScreenshotIsNotOne(name: String) {
  #expect(Screenshot(fileName: name) == nil)
}

@Test func libraryGroupsScreenshotsByTheDayTheyWereTaken() throws {
  let store = FakeScreenshotStore([newest, middle, oldest])
  let now = try #require(Screenshot(fileName: newest)).takenAt
  let library = ScreenshotLibrary(store: store, now: { now })
  library.refresh()
  var calendar = Calendar(identifier: .gregorian)
  calendar.locale = Locale(identifier: "en_US")
  let days = library.days(calendar: calendar)
  #expect(days.map(\.title) == ["Today", "Yesterday", "December 11, 2026"])
  #expect(days.map { $0.items.map(\.id) } == [[newest], [middle], [oldest]])
}

@Test func libraryListsScreenshotsNewestFirst() {
  let library = makeLibrary(FakeScreenshotStore(["notes.txt"]))
  #expect(library.screenshots.map(\.id) == [newest, middle, oldest])
  #expect(library.viewed == nil)
  #expect(library.previous == nil)
  #expect(library.next == nil)
}

@Test func viewerStepsBetweenScreenshotsWithinTheList() {
  let library = makeLibrary()
  library.view(newest)
  #expect(library.viewed?.id == newest)
  #expect(library.previous == nil)
  #expect(library.next?.id == middle)
  library.showPrevious()
  #expect(library.viewedID == newest)

  library.showNext()
  #expect(library.viewedID == middle)
  #expect(library.previous?.id == newest)
  #expect(library.next?.id == oldest)

  library.showNext()
  library.showNext()
  #expect(library.viewedID == oldest)
  #expect(library.next == nil)

  library.closeViewer()
  #expect(library.viewed == nil)
}

@Test func viewerClosesOnceItsScreenshotIsNoLongerListed() {
  let store = FakeScreenshotStore()
  let library = makeLibrary(store)
  library.view(middle)
  store.list.append("2026-12-14-09-00-00-000.png")
  library.refresh()
  #expect(library.viewedID == middle)

  store.list.removeAll { $0 == middle }
  library.refresh()
  #expect(library.viewedID == nil)
}

@Test func libraryDeletesAScreenshotAfterAsking() {
  let store = FakeScreenshotStore()
  let library = makeLibrary(store)
  library.deletePending()
  #expect(store.deleted.isEmpty)

  library.confirmDeleting(middle)
  #expect(library.isConfirmingDeletion)
  #expect(library.pendingDeletionID == middle)
  library.deletePending()
  #expect(store.deleted == [middle])
  #expect(library.pendingDeletionID == nil)
  #expect(library.screenshots.map(\.id) == [newest, oldest])
  #expect(library.viewedID == nil)
}

@Test func viewerAsksAboutDeletingOnlyWhileViewing() {
  let library = makeLibrary()
  library.confirmDeletingViewed()
  #expect(!library.isConfirmingDeletion)

  library.view(oldest)
  library.confirmDeletingViewed()
  #expect(library.isConfirmingDeletion)
  #expect(library.pendingDeletionID == oldest)
}

@Test func deletingTheViewedScreenshotViewsTheOneAfterItOrBeforeItOrNone() {
  let library = makeLibrary()
  library.view(newest)
  library.confirmDeletingViewed()
  library.deletePending()
  #expect(library.viewedID == middle)

  library.showNext()
  library.confirmDeletingViewed()
  library.deletePending()
  #expect(library.viewedID == middle)

  library.confirmDeletingViewed()
  library.deletePending()
  #expect(library.viewedID == nil)
  #expect(library.screenshots.isEmpty)
}

@Test func deletingAnotherScreenshotKeepsViewingTheViewedOne() {
  let library = makeLibrary()
  library.view(middle)
  library.confirmDeleting(oldest)
  library.deletePending()
  #expect(library.viewedID == middle)
}

@Test func thumbnailsLoadOnceAtTheirSize() async {
  let store = FakeScreenshotStore()
  let library = makeLibrary(store)
  #expect(library.loadedThumbnail(of: newest) == nil)
  #expect(await library.thumbnail(of: newest) != nil)
  #expect(await library.thumbnail(of: newest) != nil)
  #expect(library.loadedThumbnail(of: newest) != nil)
  #expect(store.thumbnailLoads.map(\.name) == [newest])
  #expect(store.thumbnailLoads.map(\.maxPixelSize) == [ScreenshotLibrary.thumbnailPixelSize])
  #expect(await library.image(of: newest) != nil)
}

@Test func deletingAScreenshotForgetsItsThumbnail() async {
  let library = makeLibrary()
  _ = await library.thumbnail(of: newest)
  library.confirmDeleting(newest)
  library.deletePending()
  #expect(library.loadedThumbnail(of: newest) == nil)
}
