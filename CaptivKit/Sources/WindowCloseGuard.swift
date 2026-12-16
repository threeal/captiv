import AppKit
import SwiftUI

/// Turns closing the window it's in into quitting while recording, so that ``QuitConfirmation`` asks first, since
/// closing Captiv's only window quits it anyway.
struct WindowCloseGuard: NSViewRepresentable {
  let model: CaptureModel

  func makeNSView(context: Context) -> GuardView {
    let view = GuardView()
    view.model = model
    return view
  }

  func updateNSView(_ view: GuardView, context: Context) {}

  /// Puts a ``CloseGuardDelegate`` in front of its window's delegate once it's in a window.
  final class GuardView: NSView {
    /// The model whose recording makes closing quit instead, given right after it's made.
    var model: CaptureModel?
    private var delegate: CloseGuardDelegate?

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard let window, let model, delegate == nil else { return }
      let delegate = CloseGuardDelegate(model: model, original: window.delegate)
      window.delegate = delegate
      self.delegate = delegate
    }
  }
}

/// A window delegate that quits instead of closing while recording, passing everything else on to the window's own
/// delegate.
final class CloseGuardDelegate: NSObject, NSWindowDelegate {
  private let model: CaptureModel
  // AppKit asks which messages it answers from any thread, though a window's delegate is only ever used on the main
  // one, and the window's own delegate never changes once kept here.
  nonisolated(unsafe) private let original: (any NSWindowDelegate)?

  init(model: CaptureModel, original: (any NSWindowDelegate)?) {
    self.model = model
    self.original = original
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    // Closes unless the window's own delegate says not to.
    guard model.isRecording else { return original?.windowShouldClose?(sender) != false }
    NSApp.terminate(nil)
    return false
  }

  nonisolated override func responds(to selector: Selector!) -> Bool {
    super.responds(to: selector) || original?.responds(to: selector) == true
  }

  nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
    original?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
  }
}
