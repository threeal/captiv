import Foundation
import Observation

/// Selects an audio and a video input and plays them until stopped, keeping the Mac awake while either plays and tracking the audio's recent levels.
///
/// Neither kind plays until ``checkAccess()`` finds its access allowed: microphone access for audio and camera access for video.
@Observable
public final class CaptureModel {
  /// The inputs playing together, compared to tell playback only when they change.
  private struct PlayingInputs: Equatable {
    var audioID: String?
    var videoID: String?
    var videoModeID: String?
  }

  /// How many recent levels ``levels`` keeps.
  static let levelCount = 24

  /// The level, in dB, shown as silence; anything quieter is shown the same.
  static let silentDecibels: Float = -50

  public let audio: InputSelection
  public let video: InputSelection

  /// Shows the playing video input.
  public let preview: any VideoPreview

  /// The modes the selected video input provides, or none while no video input is selected.
  public private(set) var videoModes: [VideoMode] = []

  /// The ID of the mode the selected video input plays in.
  public private(set) var selectedVideoModeID: String?

  /// When the current recording started, or nil while not recording.
  public private(set) var recordingStart: Date?

  /// The size of the current recording so far, in bytes, as of the last ``sampleRecording()``.
  public private(set) var recordedBytes: Int64 = 0

  /// How many screenshots have been saved, which grows with each one so it can be confirmed.
  public private(set) var savedScreenshots = 0

  /// Whether the playing inputs are being recorded.
  public var isRecording: Bool {
    recordingStart != nil
  }

  /// Whether microphone access is allowed, or nil until ``checkAccess()`` has asked.
  public private(set) var hasMicrophoneAccess: Bool?

  /// Whether camera access is allowed, or nil until ``checkAccess()`` has asked.
  public private(set) var hasCameraAccess: Bool?

  /// The recent levels of the playing audio input, oldest first, each from 0 for silence to 1 for full scale.
  public private(set) var levels = Array(repeating: 0.0, count: levelCount)

  /// Whether there's an audio input to pick or one selected, with microphone access not denied.
  public var canPlayAudio: Bool {
    hasMicrophoneAccess != false && (!audio.inputs.isEmpty || audio.selectedID != nil)
  }

  /// Whether there's a video input to pick or one selected, with camera access not denied.
  public var canPlayVideo: Bool {
    hasCameraAccess != false && (!video.inputs.isEmpty || video.selectedID != nil)
  }

  @ObservationIgnored private var playing = PlayingInputs()

  /// The video input ``videoModes`` were listed for, so they're only listed again when another one is selected.
  @ObservationIgnored private var videoModesInputID: String?

  private let videoModeProvider: any VideoModeProvider
  private let playback: any CapturePlayback
  private let recorder: any CaptureRecorder
  private let screenshots: any ScreenshotSaver
  private let levelSource: any AudioLevelSource
  private let sleepBlocker: any SleepBlocker
  private let microphoneAccess: any CaptureAccess
  private let cameraAccess: any CaptureAccess

  public init(
    audioInputs: any CaptureInputProvider,
    videoInputs: any CaptureInputProvider,
    videoModes videoModeProvider: any VideoModeProvider,
    playback: any CapturePlayback,
    recorder: any CaptureRecorder,
    screenshots: any ScreenshotSaver,
    preview: any VideoPreview,
    levels levelSource: any AudioLevelSource,
    sleepBlocker: any SleepBlocker,
    microphoneAccess: any CaptureAccess,
    cameraAccess: any CaptureAccess
  ) {
    audio = InputSelection(provider: audioInputs)
    video = InputSelection(provider: videoInputs)
    self.videoModeProvider = videoModeProvider
    self.playback = playback
    self.recorder = recorder
    self.screenshots = screenshots
    self.preview = preview
    self.levelSource = levelSource
    self.sleepBlocker = sleepBlocker
    self.microphoneAccess = microphoneAccess
    self.cameraAccess = cameraAccess
    audio.onChange = { [weak self] in self?.updatePlayback() }
    video.onChange = { [weak self] in
      self?.updateVideoModes()
      self?.updatePlayback()
    }
  }

  /// Asks for microphone and camera access, then plays or stops each kind of input to match the answers.
  ///
  /// The user is only asked the first time. Afterwards, the answers stay the same until Captiv is reopened, since macOS has it reopened whenever its access changes in System Settings.
  public func checkAccess() async {
    hasMicrophoneAccess = await microphoneAccess.requestAccess()
    hasCameraAccess = await cameraAccess.requestAccess()
    updatePlayback()
  }

  /// Lists the audio and video inputs again, selects the default of each, and plays them.
  public func refresh() {
    audio.refresh()
    video.refresh()
    updateVideoModes()
    updatePlayback()
  }

  /// Lists the audio and video inputs again each time one connects or disconnects, until the calling task is cancelled.
  public func watchInputs() async {
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await self.audio.watch() }
      group.addTask { await self.video.watch() }
    }
  }

  /// Plays the selected video input in the mode with the given ID.
  public func selectVideoMode(_ modeID: String?) {
    selectedVideoModeID = modeID
    updatePlayback()
  }

  /// Starts recording the playing inputs while not recording, or stops recording while recording.
  ///
  /// Nothing starts while no input plays.
  public func toggleRecording() {
    if isRecording {
      stopRecording()
    } else if playing.audioID != nil || playing.videoID != nil {
      recorder.startRecording()
      recordingStart = Date()
      recordedBytes = 0
    }
  }

  /// Saves the playing video input's current frame as a screenshot, counting it once saved.
  ///
  /// Nothing is saved while no video input plays.
  public func saveScreenshot() async {
    guard playing.videoID != nil else { return }
    if await screenshots.saveScreenshot() {
      savedScreenshots += 1
    }
  }

  /// Reads how large the current recording has grown, or notices that it ended on its own.
  public func sampleRecording() {
    guard isRecording else { return }
    if let bytes = recorder.recordedBytes() {
      recordedBytes = bytes
    } else {
      recordingStart = nil
    }
  }

  /// Reads the playing audio input's level now, adding it to ``levels`` and dropping the oldest.
  public func sampleLevel() {
    let decibels = levelSource.level() ?? Self.silentDecibels
    let level = Double(1 - min(max(decibels / Self.silentDecibels, 0), 1))
    levels = Array(levels.dropFirst()) + [level]
  }

  /// Plays each selected input whose access is allowed, and keeps the Mac awake while any plays.
  ///
  /// Once no input plays, any recording stops, since there's nothing left to record.
  private func updatePlayback() {
    var next = PlayingInputs()
    next.audioID = hasMicrophoneAccess == true ? audio.availableID : nil
    next.videoID = hasCameraAccess == true ? video.availableID : nil
    next.videoModeID = next.videoID != nil ? selectedVideoModeID : nil
    guard next != playing else { return }
    if next.audioID == nil && next.videoID == nil && isRecording {
      stopRecording()
    }
    playing = next
    playback.play(
      audioInputID: next.audioID, videoInputID: next.videoID, videoModeID: next.videoModeID)
    sleepBlocker.setBlocking(next.audioID != nil || next.videoID != nil)
  }

  /// Lists the selected video input's modes and selects the one it's in now, unless they were already listed for it.
  private func updateVideoModes() {
    guard video.selectedID != videoModesInputID else { return }
    videoModesInputID = video.selectedID
    if let inputID = video.selectedID {
      videoModes = videoModeProvider.modes(ofInputID: inputID)
      selectedVideoModeID = videoModeProvider.activeModeID(ofInputID: inputID)
    } else {
      videoModes = []
      selectedVideoModeID = nil
    }
  }

  private func stopRecording() {
    recorder.stopRecording()
    recordingStart = nil
  }
}
