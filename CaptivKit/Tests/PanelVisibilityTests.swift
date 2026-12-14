import Testing

@testable import CaptivKit

@Test func panelStartsShown() {
  #expect(PanelVisibility(pointerHideDelay: .zero).isVisible)
}

@Test func hidingHidesPanelWhenAllowed() {
  let panel = PanelVisibility(pointerHideDelay: .zero)
  panel.hide(canHide: true)
  #expect(!panel.isVisible)
}

@Test func hidingKeepsPanelWhenNotAllowed() {
  let panel = PanelVisibility(pointerHideDelay: .zero)
  panel.hide(canHide: false)
  #expect(panel.isVisible)
}

@Test func togglingHidesShownPanelAndShowsHiddenOne() {
  let panel = PanelVisibility(pointerHideDelay: .zero)
  panel.toggle(canHide: true)
  #expect(!panel.isVisible)
  panel.toggle(canHide: false)
  #expect(panel.isVisible)
}

@Test func togglingKeepsPanelWhenHidingIsNotAllowed() {
  let panel = PanelVisibility(pointerHideDelay: .zero)
  panel.toggle(canHide: false)
  #expect(panel.isVisible)
}

@Test func pointerHidesAfterStayingStillWhilePanelIsHidden() async {
  let panel = PanelVisibility(pointerHideDelay: .zero)
  panel.hide(canHide: true)
  panel.pointerMoved()
  await panel.pendingPointerHide?.value
  #expect(panel.pointerHides == 1)
}

@Test func pointerStaysWhilePanelShows() {
  let panel = PanelVisibility(pointerHideDelay: .zero)
  panel.pointerMoved()
  #expect(panel.pendingPointerHide == nil)
}

@Test func movingAgainRestartsPointerDelay() async {
  let panel = PanelVisibility(pointerHideDelay: .seconds(60))
  panel.hide(canHide: true)
  panel.pointerMoved()
  let first = panel.pendingPointerHide
  panel.pointerMoved()
  await first?.value
  #expect(panel.pointerHides == 0)
  #expect(panel.pendingPointerHide != nil)
}

@Test func leavingOrShowingStopsPointerDelay() {
  let panel = PanelVisibility(pointerHideDelay: .seconds(60))
  panel.hide(canHide: true)
  panel.pointerMoved()
  panel.pointerLeft()
  #expect(panel.pendingPointerHide == nil)
  panel.pointerMoved()
  panel.show()
  #expect(panel.pendingPointerHide == nil)
}
