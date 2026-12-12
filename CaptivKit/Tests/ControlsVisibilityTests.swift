import Testing

@testable import CaptivKit

@Test func controlsStartShown() {
  #expect(ControlsVisibility(hideDelay: .zero).isVisible)
}

@Test func showingHidesAgainAfterDelay() async {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.show()
  await controls.pendingHide?.value
  #expect(!controls.isVisible)
}

@Test func showingAgainRestartsDelay() async {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.show()
  let first = controls.pendingHide
  controls.show()
  await first?.value
  #expect(controls.isVisible)
  #expect(controls.pendingHide != nil)
}

@Test func togglingHidesShownControlsAtOnce() {
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  controls.show()
  controls.toggle()
  #expect(!controls.isVisible)
  #expect(controls.pendingHide == nil)
}

@Test func togglingShowsHiddenControlsUntilDelay() async {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.toggle()
  controls.toggle()
  #expect(controls.isVisible)
  await controls.pendingHide?.value
  #expect(!controls.isVisible)
}

@Test func pointerOverControlsKeepsThemShown() {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.show()
  controls.setPointerOverControls(true)
  #expect(controls.isVisible)
  #expect(controls.pendingHide == nil)
}

@Test func pointerLeavingControlsHidesThemAfterDelay() async {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.show()
  controls.setPointerOverControls(true)
  controls.setPointerOverControls(false)
  await controls.pendingHide?.value
  #expect(!controls.isVisible)
}

@Test func openMenuKeepsControlsShown() async {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.show()
  controls.setMenuOpen(true)
  #expect(controls.pendingHide == nil)
  controls.setMenuOpen(false)
  await controls.pendingHide?.value
  #expect(!controls.isVisible)
}

@Test func hidingForgetsPointerOverControls() async {
  let controls = ControlsVisibility(hideDelay: .zero)
  controls.setPointerOverControls(true)
  controls.toggle()
  controls.toggle()
  await controls.pendingHide?.value
  #expect(!controls.isVisible)
}
