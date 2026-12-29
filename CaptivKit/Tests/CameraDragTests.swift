import CoreGraphics
import Testing

@testable import CaptivKit

private let picture = CGRect(x: 0, y: 0, width: 1000, height: 600)

private let preview = CameraDrag.Target(
  handle: .preview, start: .standard, picture: picture, aspectRatio: 16.0 / 9.0)

private let corner = CameraDrag.Target(
  handle: .corner(.topLeading), start: .standard, picture: picture, aspectRatio: 16.0 / 9.0)

@Test func draggingPreviewFollowsMouseAndPlacesItOnceReleased() {
  let model = makeStandInModel()
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  let drag = CameraDrag(place: model.placeCamera, controls: controls)
  let translation = CGSize(width: -100, height: -50)
  let moved = model.cameraPlacement.moved(by: translation, in: picture, aspectRatio: 16.0 / 9.0)
  drag.change(preview, by: CGSize(width: -10, height: 0))
  drag.change(preview, by: translation)
  #expect(drag.placement == moved)
  #expect(model.cameraPlacement == .standard)
  drag.end(preview, by: translation)
  #expect(drag.placement == nil)
  #expect(model.cameraPlacement == moved)
  #expect(!controls.isVisible)
}

@Test func draggingCornerResizesPreview() {
  let model = makeStandInModel()
  let drag = CameraDrag(
    place: model.placeCamera, controls: ControlsVisibility(hideDelay: .seconds(60)))
  let translation = CGSize(width: -100, height: -100)
  let resized = model.cameraPlacement.resized(
    dragging: .topLeading, by: translation, in: picture, aspectRatio: 16.0 / 9.0)
  drag.change(corner, by: translation)
  #expect(drag.placement == resized)
  drag.end(corner, by: translation)
  #expect(model.cameraPlacement == resized)
}

@Test func releasingPreviewWithoutMovingTogglesControls() {
  let model = makeStandInModel()
  let controls = ControlsVisibility(hideDelay: .seconds(60))
  let drag = CameraDrag(place: model.placeCamera, controls: controls)
  drag.change(preview, by: CGSize(width: 1, height: 1))
  drag.end(preview, by: CGSize(width: 1, height: 1))
  #expect(controls.isVisible)
  #expect(drag.placement == nil)
  #expect(model.cameraPlacement == .standard)
}
