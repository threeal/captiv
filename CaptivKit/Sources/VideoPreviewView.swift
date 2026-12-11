import SwiftUI

/// Hosts the view a ``VideoPreview`` makes.
struct VideoPreviewView: NSViewRepresentable {
  let preview: any VideoPreview

  func makeNSView(context: Context) -> NSView {
    preview.makeView()
  }

  func updateNSView(_ view: NSView, context: Context) {}
}
