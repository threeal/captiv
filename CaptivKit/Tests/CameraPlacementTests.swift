import CoreGraphics
import Testing

@testable import CaptivKit

/// A picture whose area inside the margin is 968×568 points, from (16, 16).
private let picture = CGRect(x: 0, y: 0, width: 1000, height: 600)

private func isClose(_ first: Double, _ second: Double) -> Bool {
  abs(first - second) < 1e-9
}

@Test func cameraPlacementKeepsSharesWithinWhatItCanTake() {
  #expect(CameraPlacement(x: -1, y: 2, width: 3) == CameraPlacement(x: 0, y: 1, width: 1))
  #expect(CameraPlacement(x: 0.5, y: 0.5, width: 0).width == 0.1)
}

@Test func pictureFrameFitsShapeInMiddleOrTakesWholeView() {
  #expect(
    CameraPlacement.pictureFrame(aspectRatio: nil, in: CGSize(width: 800, height: 600))
      == CGRect(x: 0, y: 0, width: 800, height: 600))
  #expect(
    CameraPlacement.pictureFrame(aspectRatio: 2, in: CGSize(width: 1000, height: 1000))
      == CGRect(x: 0, y: 250, width: 1000, height: 500))
  #expect(
    CameraPlacement.pictureFrame(aspectRatio: 4.0 / 3.0, in: CGSize(width: 1600, height: 900))
      == CGRect(x: 200, y: 0, width: 1200, height: 900))
}

@Test func standardPlacementIsAQuarterWideAtBottomRight() {
  #expect(
    CameraPlacement.standard.frame(in: picture, aspectRatio: 2)
      == CGRect(x: 742, y: 463, width: 242, height: 121))
}

@Test func frameShrinksToFitPictureHeight() {
  #expect(
    CameraPlacement(x: 1, y: 0, width: 1).frame(in: picture, aspectRatio: 1)
      == CGRect(x: 416, y: 16, width: 568, height: 568))
}

@Test func framePlacedInsideOffsetPicture() {
  let offsetPicture = picture.offsetBy(dx: 100, dy: 50)
  #expect(
    CameraPlacement(x: 0, y: 0, width: 0.25).frame(in: offsetPicture, aspectRatio: 2)
      == CGRect(x: 116, y: 66, width: 242, height: 121))
}

@Test func movingFollowsDragAndStopsAtPictureEdges() {
  #expect(
    CameraPlacement.standard.moved(by: CGSize(width: -363, height: 0), in: picture, aspectRatio: 2)
      == CameraPlacement(x: 0.5, y: 1, width: 0.25))
  #expect(
    CameraPlacement.standard.moved(
      by: CGSize(width: -2000, height: -2000), in: picture, aspectRatio: 2)
      == CameraPlacement(x: 0, y: 0, width: 0.25))
}

@Test func movingWithoutRoomKeepsItAtTheEnd() {
  #expect(
    CameraPlacement(x: 0.3, y: 0.3, width: 1).moved(by: .zero, in: picture, aspectRatio: 1)
      == CameraPlacement(x: 0.3, y: 1, width: 568.0 / 968.0))
}

@Test func movingOnEmptyPictureTakesSmallestWidth() {
  #expect(
    CameraPlacement.standard.moved(by: .zero, in: .zero, aspectRatio: 1)
      == CameraPlacement(x: 1, y: 1, width: 0.1))
}

@Test func resizingKeepsOppositeCornerAndShape() {
  let grown = CameraPlacement(x: 1, y: 1, width: 342.0 / 968.0)
  #expect(
    CameraPlacement.standard.resized(
      dragging: .topLeading, by: CGSize(width: -100, height: 0), in: picture, aspectRatio: 2)
      == grown)
  #expect(
    CameraPlacement.standard.resized(
      dragging: .topLeading, by: CGSize(width: 10, height: -50), in: picture, aspectRatio: 2)
      == grown)
  let frame = grown.frame(in: picture, aspectRatio: 2)
  #expect(isClose(frame.minX, 642))
  #expect(isClose(frame.minY, 413))
  #expect(isClose(frame.width, 342))
}

@Test func resizingGrowsNoFurtherThanPictureEdges() {
  #expect(
    CameraPlacement.standard.resized(
      dragging: .topLeading, by: CGSize(width: -2000, height: 0), in: picture, aspectRatio: 2)
      == CameraPlacement(x: 1, y: 1, width: 1))
  let topLeft = CameraPlacement(x: 0, y: 0, width: 0.25)
  #expect(
    topLeft.resized(
      dragging: .bottomTrailing, by: CGSize(width: 0, height: 2000), in: picture, aspectRatio: 2
    )
    .frame(in: picture, aspectRatio: 2) == CGRect(x: 16, y: 16, width: 968, height: 484))
}

@Test func resizingShrinksNoSmallerThanMinimum() {
  let shrunk = CameraPlacement.standard.resized(
    dragging: .bottomTrailing, by: CGSize(width: -1000, height: 0), in: picture, aspectRatio: 2)
  let frame = shrunk.frame(in: picture, aspectRatio: 2)
  #expect(isClose(shrunk.width, 0.1))
  #expect(isClose(frame.minX, 742))
  #expect(isClose(frame.minY, 463))
}

@Test func resizingFromTrailingTopCornerKeepsBottomLeadingOne() {
  let topLeft = CameraPlacement(x: 0, y: 1, width: 0.25)
  let frame = topLeft.resized(
    dragging: .topTrailing, by: CGSize(width: 100, height: 0), in: picture, aspectRatio: 2
  ).frame(in: picture, aspectRatio: 2)
  #expect(isClose(frame.minX, 16))
  #expect(isClose(frame.maxY, 584))
  #expect(isClose(frame.width, 342))
}
