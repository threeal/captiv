import AVFoundation
import AppKit
import CaptivKit

/// Shows a real camera in its own capture session, apart from ``CaptureSession``'s, filling the view it's shown in, and
/// records it into a movie of its own in the Movies folder.
///
/// Recording receives the frames through a data output that stays in the session and keeps delivering even while not
/// recording, since enabling one on a running session reconfigures it and blanks the preview.
/// Every change to the session runs on one serial queue, since starting a session blocks until it's running.
public nonisolated final class CameraSession: CameraPlayback, CaptureRecorder, VideoPreview,
  @unchecked Sendable
{
  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "captiv.camera-session")
  private var input: AVCaptureDeviceInput?
  private let recorder = MovieRecorder()

  public init() {
    if session.canAddOutput(recorder.videoOutput) {
      session.addOutput(recorder.videoOutput)
    }
    // Finishes any recording before Captiv quits, so the file is complete.
    NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: nil
    ) { [recorder] _ in
      recorder.stopAndWait()
    }
  }

  public func play(cameraInputID: String?, modeID: String?) {
    queue.async {
      self.session.beginConfiguration()
      self.input = self.session.replaceInput(self.input, withDeviceID: cameraInputID)
      self.session.commitConfiguration()

      // Applied after committing, so the session's own format choice for a newly added input doesn't replace it.
      if let device = self.input?.device, let modeID {
        VideoModeDiscovery.apply(modeID: modeID, to: device)
      }

      self.session.run(while: self.input != nil)
    }
  }

  public func startRecording(named name: String, quality: Double) {
    queue.async {
      let video = self.input.flatMap { input in
        self.session.synchronizationClock.map {
          (input.device.activeFormat.formatDescription, $0)
        }
      }
      let url = userFileURL(in: "Movies", named: "\(name).mov")
      self.recorder.start(url: url, video: video, audio: nil, quality: quality)
    }
  }

  public func stopRecording() {
    queue.async {
      self.recorder.stop()
    }
  }

  public func recordedBytes() -> Int64? {
    recorder.recordedBytes()
  }

  @MainActor public func makeView() -> NSView {
    PreviewLayerView(session: session, gravity: .resizeAspectFill)
  }
}
