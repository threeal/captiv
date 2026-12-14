import AVFoundation
import AppKit
import CaptivKit
import CoreImage

/// Captures from a real audio and video input, plays the audio through the Mac's default output, shows the video,
/// reports the audio's level, records both into a movie in the Movies folder, and saves screenshots of the video into
/// the Pictures folder.
///
/// The video and audio are captured in separate sessions, each started and stopped on its own, so the picture shows
/// as soon as it arrives instead of being held back to match the sound, which arrives later.
/// Recording receives the same frames and samples through data outputs that stay in both sessions and keep delivering
/// even while not recording, since enabling one on a running session reconfigures it and blanks the preview.
/// Every change to the sessions runs on one serial queue, since starting a session blocks until it's running.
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

  public init() {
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
    PreviewLayerView(session: videoSession, gravity: .resizeAspect)
  }

  public func startRecording(quality: Double) {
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
      let url = Self.newFileURL(in: "Movies", pathExtension: "mov")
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

  /// Saves the newest video frame at its full size as a PNG, away from the main thread since encoding takes a moment.
  @concurrent public func saveScreenshot() async -> Bool {
    guard let frame = recorder.latestVideoFrame(),
      let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
    else { return false }
    let url = Self.newFileURL(in: "Pictures", pathExtension: "png")
    do {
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

    // Applied after committing, so the session's own format choice for a newly added input doesn't replace it.
    if let device = videoInput?.device, let modeID {
      VideoModeDiscovery.apply(modeID: modeID, to: device)
    }

    videoSession.run(while: videoInput != nil)
  }

  private func switchAudioInput(to deviceID: String?, modeID: String?) {
    audioSession.beginConfiguration()
    audioInput = audioSession.replaceInput(audioInput, withDeviceID: deviceID)
    audioSession.commitConfiguration()

    // Applied after committing, like the video mode, so the session's own format choice doesn't replace it.
    if let device = audioInput?.device, let modeID {
      AudioModeDiscovery.apply(modeID: modeID, to: device)
    }

    audioSession.run(while: audioInput != nil)
  }

  /// A new file in the given folder of the user's home, named by the current time down to the millisecond, such as
  /// "captiv-2026-12-13-21-04-11-482.mov", so files made within the same second still get their own names.
  ///
  /// The real folder is found through the user's home directory, since the sandbox points the usual lookup at Captiv's
  /// own container.
  private static func newFileURL(in folder: String, pathExtension: String) -> URL {
    let home =
      getpwuid(getuid()).map { URL(fileURLWithPath: String(cString: $0.pointee.pw_dir)) }
      ?? FileManager.default.homeDirectoryForCurrentUser
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
    return home.appending(
      path: "\(folder)/captiv-\(formatter.string(from: Date())).\(pathExtension)")
  }
}
