import SwiftUI
import Testing

@testable import CaptivKit

private let middle = CGSize(width: 160, height: 28)
private let trailing = CGSize(width: 200, height: 28)

@Test func topBarCentersMiddleWhenItClearsTrailing() {
  #expect(
    TopBarLayout.frames(middle: middle, trailing: trailing, width: 800)
      == TopBarLayout.Frames(
        middle: CGRect(x: 320, y: 0, width: 160, height: 28),
        trailing: CGRect(x: 600, y: 0, width: 200, height: 28)))
}

@Test func topBarPutsMiddleBesideTrailingWhenCenteringWouldOverlap() {
  #expect(
    TopBarLayout.frames(middle: middle, trailing: trailing, width: 500)
      == TopBarLayout.Frames(
        middle: CGRect(x: 132, y: 0, width: 160, height: 28),
        trailing: CGRect(x: 300, y: 0, width: 200, height: 28)))
}

@Test func topBarPutsMiddleAboveTrailingWhenBesideDoesNotFit() {
  #expect(
    TopBarLayout.frames(middle: middle, trailing: trailing, width: 300)
      == TopBarLayout.Frames(
        middle: CGRect(x: 140, y: 0, width: 160, height: 28),
        trailing: CGRect(x: 100, y: 36, width: 200, height: 28)))
}

@MainActor @Test func topBarTakesTheGivenWidthAndTheHeightOfWhatItHolds() throws {
  let renderer = ImageRenderer(
    content: TopBarLayout {
      Color.red.frame(width: middle.width, height: middle.height)
      Color.blue.frame(width: trailing.width, height: trailing.height)
    })
  renderer.proposedSize = ProposedViewSize(width: 300, height: nil)
  let image = try #require(renderer.cgImage)
  #expect(CGSize(width: image.width, height: image.height) == CGSize(width: 300, height: 64))
}
