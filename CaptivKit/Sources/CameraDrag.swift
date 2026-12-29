import Observation
import SwiftUI

/// The camera preview being moved or resized by the mouse, placing it by the whole drag once released, or showing or
/// hiding the controls when released without moving, like a click on the picture.
///
/// The placement itself only changes once released, so each step of the drag starts from it.
@Observable
final class CameraDrag {
  /// What the mouse drags: the preview itself, moving it, or one of its corners, resizing it, from where it's placed,
  /// on the picture of the given frame in the camera's aspect ratio.
  struct Target {
    enum Handle {
      case preview
      case corner(CameraPlacement.Corner)
    }

    let handle: Handle
    let start: CameraPlacement
    let picture: CGRect
    let aspectRatio: Double

    /// Where dragging this by the given distance places the preview.
    func placement(by translation: CGSize) -> CameraPlacement {
      switch handle {
      case .preview:
        start.moved(by: translation, in: picture, aspectRatio: aspectRatio)
      case .corner(let corner):
        start.resized(dragging: corner, by: translation, in: picture, aspectRatio: aspectRatio)
      }
    }
  }

  /// Where the preview is being dragged to, while the mouse is held on it.
  private(set) var placement: CameraPlacement?

  private let place: (CameraPlacement) -> Void
  private let controls: ControlsVisibility

  /// A drag placing the preview through the given action once released, and showing or hiding the given controls when
  /// released without moving.
  init(place: @escaping (CameraPlacement) -> Void, controls: ControlsVisibility) {
    self.place = place
    self.controls = controls
  }

  /// Follows the mouse as it drags the given target by the given distance from where it was pressed.
  func change(_ target: Target, by translation: CGSize) {
    placement = target.placement(by: translation)
  }

  /// Places the preview once the mouse is released after dragging the given target by the given distance, or shows or
  /// hides the controls when it barely moved.
  func end(_ target: Target, by translation: CGSize) {
    if hypot(translation.width, translation.height) < ControlsVisibility.clickTolerance {
      controls.toggle()
    } else {
      place(target.placement(by: translation))
    }
    placement = nil
  }
}
