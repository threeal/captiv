import SwiftUI
import Testing

@testable import CaptivKit

@Test func controlsStartHidden() {
  let controls = ControlsVisibility(hideDelay: .zero)
  #expect(!controls.isVisible)
  #expect(controls.pendingHide == nil)
}

@Test func controlsAndPointerHideAfterStayingStill() async {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.show()
  #expect(controls.isVisible)
  await controls.pendingHide?.value
  #expect(!controls.isVisible)
  #expect(controls.pointerHides == 1)
}

@Test func showingAgainKeepsControlsAndRestartsDelay() async {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.show()
  let first = controls.pendingHide
  controls.show()
  await first?.value
  #expect(controls.isVisible)
  #expect(controls.pointerHides == 0)
  #expect(controls.pendingHide != nil)
}

@Test func holdingKeepsControlsShowingUntilReleased() async {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.hold(true)
  #expect(controls.isVisible)
  #expect(controls.pendingHide == nil)
  controls.pointerMoved(to: CGPoint(x: 10, y: 10))
  #expect(controls.pendingHide == nil)
  controls.hold(false)
  await controls.pendingHide?.value
  #expect(!controls.isVisible)
}

@Test func pressingRestartsDelayOnlyWhileControlsShow() async {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.pressed()
  #expect(!controls.isVisible)
  #expect(controls.pendingHide == nil)

  controls.show()
  let first = controls.pendingHide
  controls.pressed()
  await first?.value
  #expect(controls.isVisible)
  #expect(controls.pendingHide != nil)
  #expect(controls.pendingHide != first)
}

@Test func togglingHidesShownControlsWithPointerAndShowsHiddenOnes() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.toggle()
  #expect(controls.isVisible)
  #expect(controls.pendingHide != nil)
  controls.toggle()
  #expect(!controls.isVisible)
  #expect(controls.pendingHide == nil)
  #expect(controls.pointerHides == 1)
}

@Test func leavingHidesControlsButNotPointer() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.show()
  controls.pointerLeft()
  #expect(!controls.isVisible)
  #expect(controls.pendingHide == nil)
  #expect(controls.pointerHides == 0)
}

@Test func movingPointerShowsControlsUntilItLeaves() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.hover(.active(CGPoint(x: 10, y: 10)))
  #expect(controls.isVisible)
  controls.hover(.ended)
  #expect(!controls.isVisible)
  #expect(controls.pointerHides == 0)
}

@Test func pointerStayingPutDoesNotShowControls() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.hover(.active(CGPoint(x: 10, y: 10)))
  controls.hide()
  controls.hover(.active(CGPoint(x: 10, y: 10)))
  #expect(!controls.isVisible)
  controls.hover(.active(CGPoint(x: 11, y: 10)))
  #expect(controls.isVisible)
}

@Test func pointerComingBackToWhereItLeftShowsControls() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.hover(.active(CGPoint(x: 10, y: 10)))
  controls.hover(.ended)
  controls.hover(.active(CGPoint(x: 10, y: 10)))
  #expect(controls.isVisible)
}

@Test func clickTogglesControls() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.press(at: CGPoint(x: 100, y: 100))
  controls.press(at: CGPoint(x: 101, y: 100))
  controls.release(at: CGPoint(x: 102, y: 101))
  #expect(controls.isVisible)
  controls.press(at: CGPoint(x: 100, y: 100))
  controls.release(at: CGPoint(x: 100, y: 100))
  #expect(!controls.isVisible)
}

@Test func releasingFarFromPressDoesNotToggleControls() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.press(at: CGPoint(x: 100, y: 100))
  controls.release(at: CGPoint(x: 100, y: 110))
  #expect(!controls.isVisible)
}

@Test func releasingWithoutPressDoesNotToggleControls() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.release(at: CGPoint(x: 100, y: 100))
  #expect(!controls.isVisible)
}

@Test func pointerMovingWhilePressedIsNotAClick() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.press(at: CGPoint(x: 100, y: 100))
  controls.hover(.active(CGPoint(x: 10, y: 10)))
  controls.hide()
  controls.release(at: CGPoint(x: 100, y: 100))
  #expect(!controls.isVisible)
}
