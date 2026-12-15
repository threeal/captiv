import AVFoundation
import AppKit
import CaptivKit

/// Shows a real camera and captures a real microphone without playing it, in their own capture session, apart from
/// ``CaptureSession``'s, filling the view it's shown in, and records both into a movie of their own in the Movies folder.
///
/// Recording receives the frames through a data output that stays in the session and keeps delivering even while not
/// recording, since enabling one on a running session reconfigures it and blanks the preview.
/// Every change to the session runs on one serial queue, since starting a session blocks until it's running.
public nonisolated final class PlayerSession: PlayerPlayback, CaptureRecorder, VideoPreview,
  AudioLevelSource, @unchecked Sendable
{
  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "captiv.camera-session")
  private var input: AVCaptureDeviceInput?
  private var microphoneInput: AVCaptureDeviceInput?
  private let recorder = MovieRecorder()

  public init() {
    if session.canAddOutput(recorder.videoOutput) {
      session.addOutput(recorder.videoOutput)
    }
    if session.canAddOutput(recorder.audioOutput) {
      session.addOutput(recorder.audioOutput)
    }
    // Finishes any recording before Captiv quits, so the file is complete.
    NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: nil
    ) { [recorder] _ in
      recorder.stopAndWait()
    }
  }

  /// The microphone's level, read from the recorder's audio connection, which delivers it whether or not it's recording.
  public func level() -> Float? {
    recorder.audioOutput.connections.first?.audioChannels.map(\.averagePowerLevel).max()
  }

  public func play(
    cameraInputID: String?, cameraModeID: String?, microphoneInputID: String?,
    microphoneModeID: String?
  ) {
    queue.async {
      self.session.beginConfiguration()
      self.input = self.session.replaceInput(self.input, withDeviceID: cameraInputID)
      self.microphoneInput = self.session.replaceInput(
        self.microphoneInput, withDeviceID: microphoneInputID)
      self.session.commitConfiguration()

      // Applied after committing, so the session's own format choice for a newly added input doesn't replace it.
      if let device = self.input?.device, let cameraModeID {
        VideoModeDiscovery.apply(modeID: cameraModeID, to: device)
      }
      if let device = self.microphoneInput?.device, let microphoneModeID {
        AudioModeDiscovery.apply(modeID: microphoneModeID, to: device)
      }

      self.session.run(while: self.input != nil || self.microphoneInput != nil)
    }
  }

  public func startRecording(named name: String, quality: Double) {
    queue.async {
      let video = self.input.flatMap { input in
        self.session.synchronizationClock.map {
          (input.device.activeFormat.formatDescription, $0)
        }
      }
      let audio = self.microphoneInput.flatMap { input in
        self.session.synchronizationClock.map {
          (input.device.activeFormat.formatDescription, $0)
        }
      }
      let url = userFileURL(in: "Movies", named: "\(name).mov")
      self.recorder.start(url: url, video: video, audio: audio, quality: quality)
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
