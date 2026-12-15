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
