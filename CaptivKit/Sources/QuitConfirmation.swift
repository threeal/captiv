import AppKit

/// Asks before Captiv quits while recording, in a sheet on its window, since quitting ends the recording, offering to
/// keep recording instead, which Esc picks too.
///
/// As Captiv's app delegate, it's asked whenever Captiv is about to quit: from the menu, with Cmd-Q, or from the Dock.
/// Closing the window quits Captiv too, so ``ContentView`` turns closing it while recording into quitting, to be asked
/// the same way.
public final class QuitConfirmation: NSObject, NSApplicationDelegate {
  /// The model whose recording makes quitting ask first.
  public weak var model: CaptureModel?

  public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    // Without a window to ask in, there's nowhere the recording could be watched either.
    guard model?.isRecording == true, let window = sender.windows.first(where: \.isVisible) else {
      return .terminateNow
    }
    let alert = NSAlert()
    alert.messageText = "Stop recording and quit?"
    alert.informativeText = "Quitting Captiv stops the recording."
    alert.addButton(withTitle: "Stop Recording and Quit")
    alert.addButton(withTitle: "Keep Recording").keyEquivalent = "\u{1b}"
    alert.beginSheetModal(for: window) { response in
      sender.reply(toApplicationShouldTerminate: response == .alertFirstButtonReturn)
    }
    return .terminateLater
  }
}
