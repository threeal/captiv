import AVFoundation
import AppKit
import CaptivKit
import CoreImage

/// Captures from a real audio and video input, plays the audio through the Mac's default output, shows the video,
/// reports the audio's level, records both into a movie under the Movies folder, and saves screenshots of the video into
/// the Pictures folder.
///
/// The video and audio are captured in separate sessions, each started and stopped on its own, so the picture shows
/// as soon as it arrives instead of being held back to match the sound, which arrives later.
/// Recording receives the same frames and samples through data outputs that stay in both sessions and keep delivering
/// even while not recording, since enabling one on a running session reconfigures it and blanks the preview.
/// Every change to the sessions runs on one serial queue, since starting a session blocks until it's running.
/// The preview is made once, along with the sessions, since making one adds to a session, which mustn't happen while
/// the queue starts it.
public nonisolated final class CaptureSession: CapturePlayback, CaptureRecorder, ScreenshotSaver,
  VideoPreview, AudioLevelSource, @unchecked Sendable
{
  private let videoSession = AVCaptureSession()
  private let audioSession = AVCaptureSession()
  private let audioPreview = AVCaptureAudioPreviewOutput()
  private let queue = DispatchQueue(label: "captiv.capture-session")
  private var audioInput: AVCaptureDeviceInput?
  private var videoInput: AVCaptureDeviceInput?
  private let recorder = MovieRecorder()
  private let imageContext = CIContext()
  @MainActor private let previewView: PreviewLayerView

  @MainActor public init() {
    previewView = PreviewLayerView(session: videoSession, gravity: .resizeAspect)
    audioPreview.volume = 1
    if audioSession.canAddOutput(audioPreview) {
      audioSession.addOutput(audioPreview)
    }
    if videoSession.canAddOutput(recorder.videoOutput) {
      videoSession.addOutput(recorder.videoOutput)
    }
    if audioSession.canAddOutput(recorder.audioOutput) {
      audioSession.addOutput(recorder.audioOutput)
    }
    // Finishes any recording before Captiv quits, so the file is complete.
    NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: nil
    ) { [recorder] _ in
      recorder.stopAndWait()
    }
  }

  public func play(
    audioInputID: String?, audioModeID: String?, videoInputID: String?, videoModeID: String?
  ) {
    queue.async {
      self.switchVideoInput(to: videoInputID, modeID: videoModeID)
      self.switchAudioInput(to: audioInputID, modeID: audioModeID)
    }
  }

  @MainActor public func makeView() -> NSView {
    previewView
  }

  public func startRecording(at path: String, quality: Double) {
    queue.async {
      let video = self.videoInput.flatMap { input in
        self.videoSession.synchronizationClock.map {
          (input.device.activeFormat.formatDescription, $0)
        }
      }
      let audio = self.audioInput.flatMap { input in
        self.audioSession.synchronizationClock.map {
          (input.device.activeFormat.formatDescription, $0)
        }
      }
      let url = userFileURL(in: "Movies", named: "\(path).mov")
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

  public func recordingStart() -> Date? {
    recorder.recordingStart()
  }

  /// Saves the newest video frame at its full size as a PNG in the screenshots' folder, making the folder when it's
  /// missing, away from the main thread since encoding takes a moment.
  @concurrent public func saveScreenshot() async -> Bool {
    guard let frame = recorder.latestVideoFrame(),
      let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
    else { return false }
    let url = userFileURL(in: "Pictures", named: screenshotPath(at: Date()))
    do {
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try imageContext.writePNGRepresentation(
        of: CIImage(cvPixelBuffer: frame), to: url, format: .RGBA8, colorSpace: colorSpace)
      return true
    } catch {
      return false
    }
  }

  public func level() -> Float? {
    audioPreview.connections.first?.audioChannels.map(\.averagePowerLevel).max()
  }

  private func switchVideoInput(to deviceID: String?, modeID: String?) {
    videoSession.beginConfiguration()
    let previousInput = videoInput
    videoInput = videoSession.replaceInput(videoInput, withDeviceID: deviceID)
    videoSession.commitConfiguration()
    if videoInput !== previousInput {
      recorder.forgetLatestVideoFrame()
    }

    // Applied once running, since starting the session replaces the device's format with its own choice.
    videoSession.run(while: videoInput != nil)
    if let device = videoInput?.device, let modeID {
      VideoModeDiscovery.apply(modeID: modeID, to: device)
    }
  }

  private func switchAudioInput(to deviceID: String?, modeID: String?) {
    audioSession.beginConfiguration()
    audioInput = audioSession.replaceInput(audioInput, withDeviceID: deviceID)
    audioSession.commitConfiguration()

    // Applied once running, like the video mode, since starting the session replaces the device's format.
    audioSession.run(while: audioInput != nil)
    if let device = audioInput?.device, let modeID {
      AudioModeDiscovery.apply(modeID: modeID, to: device)
    }
  }
}
