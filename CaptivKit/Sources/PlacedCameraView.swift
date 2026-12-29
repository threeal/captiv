import SwiftUI

/// The camera in its picture's shape, placed on a picture of the given frame, following the mouse while it's dragged:
/// moving by dragging it, and resizing by dragging its corners while the controls show.
struct PlacedCameraView: View {
  /// How large, in points, each corner of the camera that resizes it is.
  private static let cornerSize = 20.0

  let preview: any VideoPreview
  let placement: CameraPlacement
  let picture: CGRect
  let aspectRatio: Double
  let drag: CameraDrag
  let controls: ControlsVisibility

  var body: some View {
    let frame = (drag.placement ?? placement).frame(in: picture, aspectRatio: aspectRatio)
    VideoPreviewView(preview: preview)
      .clipShape(.rect(cornerRadius: 12))
      .contentShape(.rect)
      .pointerStyle(.grabIdle)
      .gesture(placementGesture(.preview))
      .overlay {
        // The corners only resize while the controls show, keeping them out of the way while playing.
        ForEach(controls.isVisible ? CameraPlacement.Corner.allCases : [], id: \.self) { corner in
          Color.clear
            .frame(width: Self.cornerSize, height: Self.cornerSize)
            .contentShape(.rect)
            .pointerStyle(.frameResize(position: corner.framePosition))
            .gesture(placementGesture(.corner(corner)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: corner.alignment)
        }
      }
      .accessibilityElement()
      .accessibilityIdentifier("Camera preview")
      .frame(width: frame.width, height: frame.height)
      .position(x: frame.midX, y: frame.midY)
  }

  /// Drags the given part of the camera as the mouse drags it.
  private func placementGesture(_ handle: CameraDrag.Target.Handle) -> some Gesture {
    let target = CameraDrag.Target(
      handle: handle, start: placement, picture: picture, aspectRatio: aspectRatio)
    return DragGesture(minimumDistance: 0, coordinateSpace: .global)
      .onChanged { drag.change(target, by: $0.translation) }
      .onEnded { drag.end(target, by: $0.translation) }
  }
}

extension CameraPlacement.Corner {
  fileprivate var alignment: Alignment {
    switch self {
    case .topLeading: .topLeading
    case .topTrailing: .topTrailing
    case .bottomLeading: .bottomLeading
    case .bottomTrailing: .bottomTrailing
    }
  }

  fileprivate var framePosition: FrameResizePosition {
    switch self {
    case .topLeading: .topLeading
    case .topTrailing: .topTrailing
    case .bottomLeading: .bottomLeading
    case .bottomTrailing: .bottomTrailing
    }
  }
}
