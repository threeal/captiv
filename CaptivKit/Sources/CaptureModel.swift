import Foundation
import Observation

/// Selects an audio and a video input, each in one of its modes, and plays them while monitoring, keeping the Mac awake
/// while either plays and tracking the audio's recent levels.
///
/// A camera can also be selected, shown on its own in one of its modes, apart from the inputs that play and record, and
/// placed anywhere on the picture.
///
/// The inputs, the camera and its placement, the mode chosen for each input and camera, and the recording quality are
/// kept between sessions in the given settings store, saved as they're chosen and restored by ``refresh()``.
///
/// Each recording gets a folder of its own, holding the console's file, the player's file, and its info, which keeps
/// what the files can't tell, such as how to line them up in time.
///
/// Nothing plays until ``startMonitoring()``, and then neither kind plays without its access allowed: microphone access
/// for audio and camera access for video.
@Observable
public final class CaptureModel {
  /// The inputs playing together, compared to tell playback only when they change.
  private struct PlayingInputs: Equatable {
    var audioID: String?
    var audioModeID: String?
    var videoID: String?
    var videoModeID: String?
  }

  /// The player's camera and microphone capturing, compared to tell player playback only when they change.
  private struct PlayerInputs: Equatable {
    var cameraID: String?
    var cameraModeID: String?
    var microphoneID: String?
    var microphoneModeID: String?
  }

  /// How many recent levels ``levels`` keeps.
  static let levelCount = 24

  /// The level, in dB, shown as silence; anything quieter is shown the same.
  static let silentDecibels: Float = -50

  public let audio: InputSelection
  public let video: InputSelection

  /// The camera shown over the picture, none until one is chosen.
  public let camera: InputSelection

  /// The player's microphone, recorded along with the camera without being played, none until one is chosen.
  public let microphone: InputSelection

  /// Shows the playing video input.
  public let preview: any VideoPreview

  /// Shows the selected camera.
  public let cameraPreview: any VideoPreview

  /// The modes the selected audio input provides, or none while no audio input is selected.
  public private(set) var audioModes: [AudioMode] = []

  /// The ID of the mode the selected audio input plays in.
  public private(set) var selectedAudioModeID: String?

  /// The modes the selected video input provides, or none while no video input is selected.
  public private(set) var videoModes: [VideoMode] = []

  /// The ID of the mode the selected video input plays in.
  public private(set) var selectedVideoModeID: String?

  /// Where the camera preview sits on the picture.
  public private(set) var cameraPlacement = CameraPlacement.standard

  /// Whether the camera preview is flipped horizontally like a mirror, leaving the recording as the camera sees it.
  public private(set) var mirrorsCamera = true

  /// How much detail recordings keep, from 0 for the smallest files to 100 for the most detail.
  public private(set) var recordingQuality = 95

  /// When the current recording started, or nil while not recording.
  public private(set) var recordingStart: Date?

  /// The size of the current recording so far, in bytes, counting the inputs' file and the camera's together, as of the
  /// last ``sampleRecording()``.
  public private(set) var recordedBytes: Int64 = 0

  /// A short note on what pressing a key did, shown over the picture.
  public enum Notice: Equatable {
    /// A screenshot was saved.
    case screenshotSaved
    /// Nothing was playing to record, possibly for a selected input lacking access.
    case nothingToRecord(lacksAccess: Bool)
    /// No video was playing to take a screenshot of, possibly for the selected video input lacking access.
    case nothingToScreenshot(lacksAccess: Bool)

    /// What the note says.
    public var text: String {
      switch self {
      case .screenshotSaved: "Screenshot saved"
      case .nothingToRecord(lacksAccess: false): "Nothing to record"
      case .nothingToRecord(lacksAccess: true):
        "Nothing to record without camera or microphone access"
      case .nothingToScreenshot(lacksAccess: false): "Nothing to screenshot"
      case .nothingToScreenshot(lacksAccess: true): "Nothing to screenshot without camera access"
      }
    }
  }

  /// The latest note on what pressing a key did, if any.
  public private(set) var notice: Notice?

  /// How many notes have been noted, which grows with each one so the same note shows again each time.
  public private(set) var noticeCount = 0

  /// Whether the selected inputs and the player's camera and microphone are playing, from ``startMonitoring()`` until
  /// ``stopMonitoring()``.
  public private(set) var isMonitoring = false

  /// Whether ``start()`` waits on whether to start anyway without access that something selected lacks.
  public var isConfirmingStart = false

  /// Whether ``leaveMonitor()`` waits on whether to stop the recording, which leaving the monitor stops too.
  public var isConfirmingLeave = false

  /// Whether the playing inputs are being recorded.
  public var isRecording: Bool {
    recordingStart != nil
  }

  /// Whether microphone access is allowed, or nil while the user hasn't been asked yet.
  public private(set) var hasMicrophoneAccess: Bool?

  /// Whether camera access is allowed, or nil while the user hasn't been asked yet.
  public private(set) var hasCameraAccess: Bool?

  /// The recent levels of the playing audio input, oldest first, each from 0 for silence to 1 for full scale.
  public private(set) var levels = Array(repeating: 0.0, count: levelCount)

  /// The recent levels of the player's microphone, like ``levels``.
  public private(set) var microphoneLevels = Array(repeating: 0.0, count: levelCount)

  /// The width of the video input's picture over its height, in the mode it plays in, or nil while it isn't showing or
  /// that mode isn't known.
  public var videoAspectRatio: Double? {
    guard hasCameraAccess == true, video.availableID != nil, let mode = selectedVideoMode else {
      return nil
    }
    return Double(mode.width) / Double(mode.height)
  }

  /// Whether the console's audio is playing, needing microphone access and the selected audio input connected.
  public var isPlayingAudio: Bool {
    hasMicrophoneAccess == true && audio.availableID != nil
  }

  /// Whether the player's microphone is being captured, needing microphone access and the selected microphone
  /// connected.
  public var isCapturingMicrophone: Bool {
    hasMicrophoneAccess == true && microphone.availableID != nil
  }

  /// Whether a camera is showing, needing camera access and the selected camera connected.
  public var isShowingCamera: Bool {
    hasCameraAccess == true && camera.availableID != nil
  }

  /// The width of the selected camera's picture over its height, in the mode it plays in, or 16:9 when that mode isn't
  /// known.
  public var cameraAspectRatio: Double {
    guard let mode = selectedCameraMode else { return 16 / 9 }
    return Double(mode.width) / Double(mode.height)
  }

  /// The modes the selected camera provides, or none while no camera is selected.
  public private(set) var cameraModes: [VideoMode] = []

  /// The ID of the mode the selected camera plays in.
  public private(set) var selectedCameraModeID: String?

  /// The mode the selected camera plays in, if it's one of its listed modes.
  public var selectedCameraMode: VideoMode? {
    cameraModes.first { $0.id == selectedCameraModeID }
  }

  /// The video encodings the selected camera provides, in the order it lists them.
  public var cameraEncodings: [String] {
    cameraModes.encodings
  }

  /// The resolutions the selected camera mode's encoding comes in, largest first.
  public var cameraResolutions: [VideoResolution] {
    selectedCameraMode.map(cameraModes.resolutions) ?? []
  }

  /// The frame rates the selected camera mode's encoding and resolution come in, fastest first.
  public var cameraFrameRates: [Double] {
    selectedCameraMode.map(cameraModes.frameRates) ?? []
  }

  /// The mode the selected audio input plays in, if it's one of its listed modes.
  public var selectedAudioMode: AudioMode? {
    audioModes.first { $0.id == selectedAudioModeID }
  }

  /// The sample rates the selected audio input provides, highest first.
  public var audioSampleRates: [Double] {
    audioModes.sampleRates
  }

  /// The numbers of channels the selected audio mode's sample rate comes with, most first.
  public var audioChannelCounts: [Int] {
    selectedAudioMode.map(audioModes.channelCounts) ?? []
  }

  /// The bit depths the selected audio mode's sample rate and number of channels come in, deepest first.
  public var audioBitDepths: [Int] {
    selectedAudioMode.map(audioModes.bitDepths) ?? []
  }

  /// The modes the selected microphone provides, or none while no microphone is selected.
  public private(set) var microphoneModes: [AudioMode] = []

  /// The ID of the mode the selected microphone is captured in.
  public private(set) var selectedMicrophoneModeID: String?

  /// The mode the selected microphone is captured in, if it's one of its listed modes.
  public var selectedMicrophoneMode: AudioMode? {
    microphoneModes.first { $0.id == selectedMicrophoneModeID }
  }

  /// The sample rates the selected microphone provides, highest first.
  public var microphoneSampleRates: [Double] {
    microphoneModes.sampleRates
  }

  /// The numbers of channels the selected microphone mode's sample rate comes with, most first.
  public var microphoneChannelCounts: [Int] {
    selectedMicrophoneMode.map(microphoneModes.channelCounts) ?? []
  }

  /// The bit depths the selected microphone mode's sample rate and number of channels come in, deepest first.
  public var microphoneBitDepths: [Int] {
    selectedMicrophoneMode.map(microphoneModes.bitDepths) ?? []
  }

  /// The video encodings the selected video input provides, in the order it lists them.
  public var videoEncodings: [String] {
    videoModes.encodings
  }

  /// The resolutions the selected video mode's encoding comes in, largest first.
  public var videoResolutions: [VideoResolution] {
    selectedVideoMode.map(videoModes.resolutions) ?? []
  }

  /// The frame rates the selected video mode's encoding and resolution come in, fastest first.
  public var videoFrameRates: [Double] {
    selectedVideoMode.map(videoModes.frameRates) ?? []
  }

  /// The mode the selected video input plays in, if it's one of its listed modes.
  public var selectedVideoMode: VideoMode? {
    videoModes.first { $0.id == selectedVideoModeID }
  }

  /// Whether there's an audio input to pick or one selected, even while microphone access is denied.
  public var canPickAudio: Bool {
    !audio.inputs.isEmpty || audio.selectedID != nil
  }

  /// Whether there's a video input to pick or one selected, even while camera access is denied.
  public var canPickVideo: Bool {
    !video.inputs.isEmpty || video.selectedID != nil
  }

  /// Whether there's a microphone to pick or one selected, even while microphone access is denied.
  public var canPickMicrophone: Bool {
    !microphone.inputs.isEmpty || microphone.selectedID != nil
  }

  /// Whether there's a camera to pick or one selected, even while camera access is denied.
  public var canPickCamera: Bool {
    !camera.inputs.isEmpty || camera.selectedID != nil
  }

  /// Whether an audio input or microphone is selected, which needs microphone access to be captured.
  private var needsMicrophoneAccess: Bool {
    audio.selectedID != nil || microphone.selectedID != nil
  }

  /// Whether a video input or camera is selected, which needs camera access to be captured.
  private var needsCameraAccess: Bool {
    video.selectedID != nil || camera.selectedID != nil
  }

  /// Whether an audio input is selected while microphone access is denied, so it can't play.
  public var audioLacksAccess: Bool {
    hasMicrophoneAccess == false && audio.selectedID != nil
  }

  /// Whether a video input is selected while camera access is denied, so it can't play.
  public var videoLacksAccess: Bool {
    hasCameraAccess == false && video.selectedID != nil
  }

  /// A note on why there's no picture, with the symbol shown by it.
  public struct VideoStatus: Equatable {
    public let text: String
    public let systemImage: String
  }

  /// Why the video input can't play: none is selected, camera access is denied, or it's disconnected; or nil while it
  /// can.
  public var videoStatus: VideoStatus? {
    if video.selectedID == nil {
      VideoStatus(text: "No video input", systemImage: "video.slash.fill")
    } else if videoLacksAccess {
      VideoStatus(text: "No camera access", systemImage: "video.slash.fill")
    } else if let input = video.missingInput {
      VideoStatus(text: "\(input.name) is disconnected", systemImage: "cable.connector.slash")
    } else {
      nil
    }
  }

  /// Whether a microphone is selected while microphone access is denied, so it can't be captured.
  public var microphoneLacksAccess: Bool {
    hasMicrophoneAccess == false && microphone.selectedID != nil
  }

  /// Whether a camera is selected while camera access is denied, so it can't be shown.
  public var cameraLacksAccess: Bool {
    hasCameraAccess == false && camera.selectedID != nil
  }

  /// Whether the selected video input or camera lacks camera access.
  public var lacksCameraAccess: Bool {
    videoLacksAccess || cameraLacksAccess
  }

  /// Whether the selected audio input or microphone lacks microphone access.
  public var lacksMicrophoneAccess: Bool {
    audioLacksAccess || microphoneLacksAccess
  }

  /// Which access the selected inputs lack, such as "No camera or microphone access".
  public var missingAccessTitle: String {
    let lacking = [lacksCameraAccess ? "camera" : nil, lacksMicrophoneAccess ? "microphone" : nil]
    return "No \(lacking.compactMap(\.self).joined(separator: " or ")) access"
  }

  /// The section of System Settings' Privacy & Security where the access the selected inputs lack is allowed: Camera
  /// while they lack camera access, and Microphone otherwise.
  public var accessSettingsURL: URL {
    let section = lacksCameraAccess ? "Privacy_Camera" : "Privacy_Microphone"
    return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(section)")!
  }

  @ObservationIgnored private var playing = PlayingInputs()

  @ObservationIgnored private var player = PlayerInputs()

  /// The camera ``cameraModes`` were listed for, so they're only listed again when another one is selected.
  @ObservationIgnored private var cameraModesInputID: String?

  /// The microphone ``microphoneModes`` were listed for, so they're only listed again when another one is selected.
  @ObservationIgnored private var microphoneModesInputID: String?

  /// Whether the inputs' file is being recorded.
  @ObservationIgnored private var isRecordingInputs = false

  /// Whether the player's file is being recorded.
  @ObservationIgnored private var isRecordingPlayer = false

  /// The size of the inputs' file, in bytes, as of the last sample, kept once it stops growing.
  @ObservationIgnored private var inputsBytes: Int64 = 0

  /// The size of the player's file, in bytes, as of the last sample, kept once it stops growing.
  @ObservationIgnored private var playerBytes: Int64 = 0

  /// The current recording's folder among the recordings.
  @ObservationIgnored private var recordingFolder = ""

  /// When the console's file of the current recording captured its first frame or sample, read once it stops.
  @ObservationIgnored private var consoleStart: Date?

  /// When the player's file of the current recording captured its first frame or sample, read once it stops.
  @ObservationIgnored private var playerStart: Date?

  /// How the camera showed as the current recording started, or nil when it wasn't recorded.
  @ObservationIgnored private var recordingCamera: RecordingInfo.Camera?

  /// The video input ``videoModes`` were listed for, so they're only listed again when another one is selected.
  @ObservationIgnored private var videoModesInputID: String?

  /// The audio input ``audioModes`` were listed for, so they're only listed again when another one is selected.
  @ObservationIgnored private var audioModesInputID: String?

  private let audioModeProvider: any AudioModeProvider
  private let videoModeProvider: any VideoModeProvider
  private let playback: any CapturePlayback
  private let playerPlayback: any PlayerPlayback
  private let recorder: any CaptureRecorder
  private let playerRecorder: any CaptureRecorder
  private let recordingInfo: any RecordingInfoSaver
  private let screenshots: any ScreenshotSaver
  private let levelSource: any AudioLevelSource
  private let microphoneLevelSource: any AudioLevelSource
  private let sleepBlocker: any SleepBlocker
  private let microphoneAccess: any CaptureAccess
  private let cameraAccess: any CaptureAccess
  private let settingsStore: any SettingsStore

  /// The settings as last saved, updated as they're chosen.
  @ObservationIgnored private var settings: CaptureSettings

  public init(
    audioInputs: any CaptureInputProvider,
    videoInputs: any CaptureInputProvider,
    cameraInputs: any CaptureInputProvider,
    microphoneInputs: any CaptureInputProvider,
    audioModes audioModeProvider: any AudioModeProvider,
    videoModes videoModeProvider: any VideoModeProvider,
    playback: any CapturePlayback,
    playerPlayback: any PlayerPlayback,
    recorder: any CaptureRecorder,
    playerRecorder: any CaptureRecorder,
    recordingInfo: any RecordingInfoSaver,
    screenshots: any ScreenshotSaver,
    preview: any VideoPreview,
    cameraPreview: any VideoPreview,
    levels levelSource: any AudioLevelSource,
    microphoneLevels microphoneLevelSource: any AudioLevelSource,
    sleepBlocker: any SleepBlocker,
    microphoneAccess: any CaptureAccess,
    cameraAccess: any CaptureAccess,
    settings settingsStore: any SettingsStore
  ) {
    audio = InputSelection(provider: audioInputs)
    video = InputSelection(provider: videoInputs)
    camera = InputSelection(provider: cameraInputs)
    microphone = InputSelection(provider: microphoneInputs)
    self.audioModeProvider = audioModeProvider
    self.videoModeProvider = videoModeProvider
    self.playback = playback
    self.playerPlayback = playerPlayback
    self.recorder = recorder
    self.playerRecorder = playerRecorder
    self.recordingInfo = recordingInfo
    self.screenshots = screenshots
    self.preview = preview
    self.cameraPreview = cameraPreview
    self.levelSource = levelSource
    self.microphoneLevelSource = microphoneLevelSource
    self.sleepBlocker = sleepBlocker
    self.microphoneAccess = microphoneAccess
    self.cameraAccess = cameraAccess
    self.settingsStore = settingsStore
    hasMicrophoneAccess = microphoneAccess.currentAccess()
    hasCameraAccess = cameraAccess.currentAccess()
    settings = settingsStore.load()
    recordingQuality = settings.recordingQuality.map { min(max($0, 0), 100) } ?? 95
    cameraPlacement = settings.cameraPlacement ?? .standard
    mirrorsCamera = settings.mirrorsCamera ?? true
    playerPlayback.mirrorPreview(mirrorsCamera)
    audio.onChange = { [weak self] in
      self?.updateAudioModes()
      self?.updatePlayback()
      self?.requestNewlyNeededAccess()
      self?.saveSettings()
    }
    video.onChange = { [weak self] in
      self?.updateVideoModes()
      self?.updatePlayback()
      self?.requestNewlyNeededAccess()
      self?.saveSettings()
    }
    microphone.onChange = { [weak self] in
      self?.updateMicrophoneModes()
      self?.updatePlayerInputs()
      self?.requestNewlyNeededAccess()
      self?.saveSettings()
    }
    camera.onChange = { [weak self] in
      self?.updateCameraModes()
      self?.updatePlayerInputs()
      self?.requestNewlyNeededAccess()
      self?.saveSettings()
    }
  }

  /// Asks for the access the selected inputs need, then plays or stops each kind of input and the camera to match the
  /// answers: microphone access for an audio input or microphone, and camera access for a video input or camera.
  ///
  /// The user is only asked the first time. Afterwards, the answers stay the same until Captiv is reopened, since macOS
  /// has it reopened whenever its access changes in System Settings.
  public func checkAccess() async {
    await requestAccess(microphone: needsMicrophoneAccess, camera: needsCameraAccess)
  }

  /// Asks for access that a selection made while monitoring needs and that was never asked for, such as once an input
  /// connects after starting with none.
  private func requestNewlyNeededAccess() {
    let asksMicrophone = needsMicrophoneAccess && hasMicrophoneAccess == nil
    let asksCamera = needsCameraAccess && hasCameraAccess == nil
    guard isMonitoring, asksMicrophone || asksCamera else { return }
    Task { await requestAccess(microphone: asksMicrophone, camera: asksCamera) }
  }

  /// Asks for the given kinds of access, then plays or stops each kind of input and the camera to match the answers.
  private func requestAccess(microphone: Bool, camera: Bool) async {
    if microphone {
      hasMicrophoneAccess = await microphoneAccess.requestAccess()
    }
    if camera {
      hasCameraAccess = await cameraAccess.requestAccess()
    }
    updatePlayback()
    updatePlayerInputs()
  }

  /// Asks for the access the selected inputs need, then starts monitoring, or first asks whether to start anyway while
  /// something selected lacks it.
  public func start() async {
    await checkAccess()
    if lacksCameraAccess || lacksMicrophoneAccess {
      isConfirmingStart = true
    } else {
      startMonitoring()
    }
  }

  /// Plays each selected input, camera and microphone whose access is allowed, until ``stopMonitoring()``.
  ///
  /// Access isn't asked for here, so ``checkAccess()`` comes first, to know before starting what can't play.
  public func startMonitoring() {
    isMonitoring = true
    updatePlayback()
    updatePlayerInputs()
  }

  /// Stops playing everything, which also stops any recording and lets the Mac sleep again, and clears the last note.
  public func stopMonitoring() {
    isMonitoring = false
    notice = nil
    updatePlayback()
    updatePlayerInputs()
  }

  /// Stops monitoring, or first asks whether to while recording, since that stops the recording too.
  public func leaveMonitor() {
    if isRecording {
      isConfirmingLeave = true
    } else {
      stopMonitoring()
    }
  }

  /// Lists the audio and video inputs and the cameras again, selects the saved input of each, or its default when none
  /// was saved, and plays them while monitoring.
  ///
  /// Unlike the inputs, the camera has no default, so none is selected until one is chosen.
  public func refresh() {
    audio.refresh(restoring: settings.audioInput)
    video.refresh(restoring: settings.videoInput)
    camera.refresh(restoring: settings.cameraInput ?? .noInput)
    microphone.refresh(restoring: settings.microphoneInput ?? .noInput)
    updateAudioModes()
    updateVideoModes()
    updateCameraModes()
    updateMicrophoneModes()
    updatePlayback()
    updatePlayerInputs()
  }

  /// Lists the audio and video inputs and the cameras again each time one connects or disconnects, until the calling
  /// task is cancelled.
  public func watchInputs() async {
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await self.audio.watch() }
      group.addTask { await self.video.watch() }
      group.addTask { await self.camera.watch() }
      group.addTask { await self.microphone.watch() }
    }
  }

  /// Plays the selected audio input in the mode with the given ID.
  public func selectAudioMode(_ modeID: String?) {
    selectedAudioModeID = modeID
    if let inputID = audio.selectedID, let mode = selectedAudioMode {
      settings.audioModes[inputID] = AudioModeSetting(mode)
    }
    updatePlayback()
    saveSettings()
  }

  /// Plays the selected audio input at the given sample rate, keeping the channels and bit depth as near as it offers.
  public func selectAudioSampleRate(_ sampleRate: Double) {
    guard let mode = selectedAudioMode else { return }
    selectAudioMode(
      audioModes.closest(
        sampleRate: sampleRate, channelCount: mode.channelCount, bitDepth: mode.bitDepth)?.id
    )
  }

  /// Plays the selected audio input with the given number of channels, keeping the bit depth as near as it offers.
  public func selectAudioChannelCount(_ channelCount: Int) {
    guard let mode = selectedAudioMode else { return }
    selectAudioMode(
      audioModes.closest(
        sampleRate: mode.sampleRate, channelCount: channelCount, bitDepth: mode.bitDepth)?.id
    )
  }

  /// Plays the selected audio input at the given bit depth.
  public func selectAudioBitDepth(_ bitDepth: Int) {
    guard let mode = selectedAudioMode else { return }
    selectAudioMode(
      audioModes.closest(
        sampleRate: mode.sampleRate, channelCount: mode.channelCount, bitDepth: bitDepth)?.id
    )
  }

  /// Plays the selected video input in the mode with the given ID.
  public func selectVideoMode(_ modeID: String?) {
    selectedVideoModeID = modeID
    if let inputID = video.selectedID, let mode = selectedVideoMode {
      settings.videoModes[inputID] = VideoModeSetting(mode)
    }
    updatePlayback()
    saveSettings()
  }

  /// Plays the selected video input in the given encoding, keeping the resolution and frame rate as near as it offers.
  public func selectVideoEncoding(_ encoding: String) {
    guard let mode = selectedVideoMode else { return }
    selectVideoMode(
      videoModes.closest(
        encoding: encoding, resolution: mode.resolution, frameRate: mode.frameRate)?.id
    )
  }

  /// Plays the selected video input at the given resolution, keeping the frame rate as near as it offers.
  public func selectVideoResolution(_ resolution: VideoResolution) {
    guard let mode = selectedVideoMode else { return }
    selectVideoMode(
      videoModes.closest(
        encoding: mode.encoding, resolution: resolution, frameRate: mode.frameRate)?.id
    )
  }

  /// Plays the selected video input at the given frame rate.
  public func selectVideoFrameRate(_ frameRate: Double) {
    guard let mode = selectedVideoMode else { return }
    selectVideoMode(
      videoModes.closest(
        encoding: mode.encoding, resolution: mode.resolution, frameRate: frameRate)?.id
    )
  }

  /// Places the camera preview on the picture.
  public func placeCamera(_ placement: CameraPlacement) {
    cameraPlacement = placement
    saveSettings()
  }

  /// Flips the camera preview horizontally like a mirror, or shows it as the camera sees it.
  public func mirrorCamera(_ mirrors: Bool) {
    mirrorsCamera = mirrors
    playerPlayback.mirrorPreview(mirrors)
    saveSettings()
  }

  /// Captures the selected microphone in the mode with the given ID.
  public func selectMicrophoneMode(_ modeID: String?) {
    selectedMicrophoneModeID = modeID
    if let inputID = microphone.selectedID, let mode = selectedMicrophoneMode {
      settings.microphoneModes[inputID] = AudioModeSetting(mode)
    }
    updatePlayerInputs()
    saveSettings()
  }

  /// Captures the selected microphone at the given sample rate, keeping the channels and bit depth as near as it
  /// offers.
  public func selectMicrophoneSampleRate(_ sampleRate: Double) {
    guard let mode = selectedMicrophoneMode else { return }
    selectMicrophoneMode(
      microphoneModes.closest(
        sampleRate: sampleRate, channelCount: mode.channelCount, bitDepth: mode.bitDepth)?.id
    )
  }

  /// Captures the selected microphone with the given number of channels, keeping the bit depth as near as it offers.
  public func selectMicrophoneChannelCount(_ channelCount: Int) {
    guard let mode = selectedMicrophoneMode else { return }
    selectMicrophoneMode(
      microphoneModes.closest(
        sampleRate: mode.sampleRate, channelCount: channelCount, bitDepth: mode.bitDepth)?.id
    )
  }

  /// Captures the selected microphone at the given bit depth.
  public func selectMicrophoneBitDepth(_ bitDepth: Int) {
    guard let mode = selectedMicrophoneMode else { return }
    selectMicrophoneMode(
      microphoneModes.closest(
        sampleRate: mode.sampleRate, channelCount: mode.channelCount, bitDepth: bitDepth)?.id
    )
  }

  /// Shows the selected camera in the mode with the given ID.
  public func selectCameraMode(_ modeID: String?) {
    selectedCameraModeID = modeID
    if let inputID = camera.selectedID, let mode = selectedCameraMode {
      settings.cameraModes[inputID] = VideoModeSetting(mode)
    }
    updatePlayerInputs()
    saveSettings()
  }

  /// Shows the selected camera in the given encoding, keeping the resolution and frame rate as near as it offers.
  public func selectCameraEncoding(_ encoding: String) {
    guard let mode = selectedCameraMode else { return }
    selectCameraMode(
      cameraModes.closest(
        encoding: encoding, resolution: mode.resolution, frameRate: mode.frameRate)?.id
    )
  }

  /// Shows the selected camera at the given resolution, keeping the frame rate as near as it offers.
  public func selectCameraResolution(_ resolution: VideoResolution) {
    guard let mode = selectedCameraMode else { return }
    selectCameraMode(
      cameraModes.closest(
        encoding: mode.encoding, resolution: resolution, frameRate: mode.frameRate)?.id
    )
  }

  /// Shows the selected camera at the given frame rate.
  public func selectCameraFrameRate(_ frameRate: Double) {
    guard let mode = selectedCameraMode else { return }
    selectCameraMode(
      cameraModes.closest(
        encoding: mode.encoding, resolution: mode.resolution, frameRate: frameRate)?.id
    )
  }

  /// Sets how much detail later recordings keep, kept between 0 and 100.
  public func selectRecordingQuality(_ quality: Int) {
    recordingQuality = min(max(quality, 0), 100)
    saveSettings()
  }

  /// The recording quality as a slider moves through it, rounded to a whole quality when set.
  public var recordingQualitySliderValue: Double {
    get { Double(recordingQuality) }
    set { selectRecordingQuality(Int(newValue.rounded())) }
  }

  /// Starts recording while not recording, or stops recording while recording.
  ///
  /// The playing inputs are recorded into the console's movie, and the player's camera and microphone into the player's,
  /// each only when there's something to record, both in a folder among the recordings named after the time it started,
  /// such as "2026-12-13-21-04-11-482". Nothing starts while neither is, noting why.
  public func toggleRecording() {
    if isRecording {
      stopRecording()
      return
    }
    let start = Date()
    let folder = "\(recordingsFolder)/\(captureTimestamp(at: start))"
    let quality = Double(recordingQuality) / 100
    if playing.audioID != nil || playing.videoID != nil {
      recorder.startRecording(at: "\(folder)/\(Recording.consoleName)", quality: quality)
      isRecordingInputs = true
    }
    if player.cameraID != nil || player.microphoneID != nil {
      playerRecorder.startRecording(at: "\(folder)/\(Recording.playerName)", quality: quality)
      isRecordingPlayer = true
    }
    if isRecordingInputs || isRecordingPlayer {
      recordingStart = start
      recordingFolder = folder
      consoleStart = nil
      playerStart = nil
      if player.cameraID != nil {
        recordingCamera = RecordingInfo.Camera(placement: cameraPlacement, mirrored: mirrorsCamera)
      } else {
        recordingCamera = nil
      }
      inputsBytes = 0
      playerBytes = 0
      recordedBytes = 0
    } else {
      let lacksAccess =
        audioLacksAccess || videoLacksAccess || cameraLacksAccess || microphoneLacksAccess
      note(.nothingToRecord(lacksAccess: lacksAccess))
    }
  }

  /// Saves the playing video input's current frame as a screenshot, noting it once saved.
  ///
  /// Nothing is saved while no video input plays, noting why.
  public func saveScreenshot() async {
    guard playing.videoID != nil else {
      note(.nothingToScreenshot(lacksAccess: videoLacksAccess))
      return
    }
    if await screenshots.saveScreenshot() {
      note(.screenshotSaved)
    }
  }

  /// Shows the given note, again from the start if it's already showing.
  private func note(_ notice: Notice) {
    self.notice = notice
    noticeCount += 1
  }

  /// Reads how large the current recording's files have grown, or notices that either ended on its own, ending the
  /// recording once neither is left.
  public func sampleRecording() {
    guard isRecording else { return }
    if isRecordingInputs {
      if let bytes = recorder.recordedBytes() {
        inputsBytes = bytes
      } else {
        consoleStart = recorder.recordingStart()
        isRecordingInputs = false
      }
    }
    if isRecordingPlayer {
      if let bytes = playerRecorder.recordedBytes() {
        playerBytes = bytes
      } else {
        playerStart = playerRecorder.recordingStart()
        isRecordingPlayer = false
      }
    }
    recordedBytes = inputsBytes + playerBytes
    endRecordingIfDone()
  }

  /// Reads the playing audio input's level now, adding it to ``levels`` and dropping the oldest.
  public func sampleLevel() {
    levels = Self.adding(levelSource.level(), to: levels)
  }

  /// Reads the player's microphone's level now, adding it to ``microphoneLevels`` and dropping the oldest.
  public func sampleMicrophoneLevel() {
    microphoneLevels = Self.adding(microphoneLevelSource.level(), to: microphoneLevels)
  }

  /// The given levels without the oldest, and with the given one in dB after them, from 0 for silence, or when there's
  /// none, to 1 for full scale.
  private static func adding(_ decibels: Float?, to levels: [Double]) -> [Double] {
    let level = Double(1 - min(max((decibels ?? silentDecibels) / silentDecibels, 0), 1))
    return Array(levels.dropFirst()) + [level]
  }

  /// Plays each selected input whose access is allowed while monitoring, and keeps the Mac awake while any plays.
  ///
  /// Once no input plays, the inputs' file stops, since there's nothing left to record in it.
  private func updatePlayback() {
    var next = PlayingInputs()
    next.audioID = isMonitoring && hasMicrophoneAccess == true ? audio.availableID : nil
    next.audioModeID = next.audioID != nil ? selectedAudioModeID : nil
    next.videoID = isMonitoring && hasCameraAccess == true ? video.availableID : nil
    next.videoModeID = next.videoID != nil ? selectedVideoModeID : nil
    guard next != playing else { return }
    if next.audioID == nil && next.videoID == nil {
      stopRecordingInputs()
    }
    playing = next
    playback.play(
      audioInputID: next.audioID,
      audioModeID: next.audioModeID,
      videoInputID: next.videoID,
      videoModeID: next.videoModeID
    )
    sleepBlocker.setBlocking(next.audioID != nil || next.videoID != nil)
  }

  /// Shows the selected camera while monitoring with camera access allowed, and captures the selected microphone while
  /// monitoring with microphone access allowed, stopping the player's file once neither is left.
  private func updatePlayerInputs() {
    var next = PlayerInputs()
    next.cameraID = isMonitoring && hasCameraAccess == true ? camera.availableID : nil
    next.cameraModeID = next.cameraID != nil ? selectedCameraModeID : nil
    next.microphoneID = isMonitoring && hasMicrophoneAccess == true ? microphone.availableID : nil
    next.microphoneModeID = next.microphoneID != nil ? selectedMicrophoneModeID : nil
    guard next != player else { return }
    if next.cameraID == nil && next.microphoneID == nil {
      stopRecordingPlayer()
    }
    player = next
    playerPlayback.play(
      cameraInputID: next.cameraID, cameraModeID: next.cameraModeID,
      microphoneInputID: next.microphoneID, microphoneModeID: next.microphoneModeID)
  }

  /// Lists the selected camera's modes and selects the one closest to the mode last chosen for it, or the one it's in
  /// now when none was chosen or none is close.
  ///
  /// The modes are listed again only when another camera is selected, or when none were listed for it yet, such as
  /// while it was disconnected.
  private func updateCameraModes() {
    guard camera.selectedID != cameraModesInputID || cameraModes.isEmpty else { return }
    cameraModesInputID = camera.selectedID
    if let inputID = camera.selectedID {
      cameraModes = videoModeProvider.modes(ofInputID: inputID)
      selectedCameraModeID =
        settings.cameraModes[inputID]?.closest(in: cameraModes)?.id
        ?? videoModeProvider.activeModeID(ofInputID: inputID)
    } else {
      cameraModes = []
      selectedCameraModeID = nil
    }
  }

  /// Lists the selected microphone's modes and selects the one closest to the mode last chosen for it, or the one it's
  /// in now when none was chosen or none is close.
  ///
  /// The modes are listed again only when another microphone is selected, or when none were listed for it yet, such as
  /// while it was disconnected.
  private func updateMicrophoneModes() {
    guard microphone.selectedID != microphoneModesInputID || microphoneModes.isEmpty else { return }
    microphoneModesInputID = microphone.selectedID
    if let inputID = microphone.selectedID {
      microphoneModes = audioModeProvider.modes(ofInputID: inputID)
      selectedMicrophoneModeID =
        settings.microphoneModes[inputID]?.closest(in: microphoneModes)?.id
        ?? audioModeProvider.activeModeID(ofInputID: inputID)
    } else {
      microphoneModes = []
      selectedMicrophoneModeID = nil
    }
  }

  /// Lists the selected audio input's modes and selects the one closest to the mode last chosen for it, or the one it's
  /// in now when none was chosen or none is close.
  ///
  /// The modes are listed again only when another input is selected, or when none were listed for it yet, such as
  /// while it was disconnected.
  private func updateAudioModes() {
    guard audio.selectedID != audioModesInputID || audioModes.isEmpty else { return }
    audioModesInputID = audio.selectedID
    if let inputID = audio.selectedID {
      audioModes = audioModeProvider.modes(ofInputID: inputID)
      selectedAudioModeID =
        settings.audioModes[inputID]?.closest(in: audioModes)?.id
        ?? audioModeProvider.activeModeID(ofInputID: inputID)
    } else {
      audioModes = []
      selectedAudioModeID = nil
    }
  }

  /// Lists the selected video input's modes and selects the one closest to the mode last chosen for it, or the one it's
  /// in now when none was chosen or none is close.
  ///
  /// The modes are listed again only when another input is selected, or when none were listed for it yet, such as
  /// while it was disconnected.
  private func updateVideoModes() {
    guard video.selectedID != videoModesInputID || videoModes.isEmpty else { return }
    videoModesInputID = video.selectedID
    if let inputID = video.selectedID {
      videoModes = videoModeProvider.modes(ofInputID: inputID)
      selectedVideoModeID =
        settings.videoModes[inputID]?.closest(in: videoModes)?.id
        ?? videoModeProvider.activeModeID(ofInputID: inputID)
    } else {
      videoModes = []
      selectedVideoModeID = nil
    }
  }

  /// Saves the chosen inputs, camera and its placement, and recording quality, along with the modes chosen for each
  /// input.
  private func saveSettings() {
    settings.audioInput = audio.setting
    settings.videoInput = video.setting
    settings.cameraInput = camera.setting
    settings.microphoneInput = microphone.setting
    settings.cameraPlacement = cameraPlacement
    settings.mirrorsCamera = mirrorsCamera
    settings.recordingQuality = recordingQuality
    settingsStore.save(settings)
  }

  private func stopRecording() {
    stopRecordingInputs()
    stopRecordingPlayer()
  }

  /// Stops the inputs' file, if it's recording, ending the recording once the camera's isn't either.
  private func stopRecordingInputs() {
    guard isRecordingInputs else { return }
    consoleStart = recorder.recordingStart()
    recorder.stopRecording()
    isRecordingInputs = false
    endRecordingIfDone()
  }

  /// Stops the player's file, if it's recording, ending the recording once the inputs' isn't either.
  private func stopRecordingPlayer() {
    guard isRecordingPlayer else { return }
    playerStart = playerRecorder.recordingStart()
    playerRecorder.stopRecording()
    isRecordingPlayer = false
    endRecordingIfDone()
  }

  private func endRecordingIfDone() {
    guard !isRecordingInputs && !isRecordingPlayer, let start = recordingStart else { return }
    recordingStart = nil
    saveRecordingInfo(startedAt: start)
  }

  /// Saves the info of the recording that started at the given time into its folder, keeping each file's start as
  /// seconds after it, or before it for a first frame or sample already on its way, and leaving out a file that captured nothing, since it's removed. Nothing is saved when neither
  /// captured anything.
  private func saveRecordingInfo(startedAt start: Date) {
    let info = RecordingInfo(
      startedAt: start,
      console: consoleStart.map { RecordingInfo.Console(start: $0.timeIntervalSince(start)) },
      player: playerStart.map {
        RecordingInfo.Player(start: $0.timeIntervalSince(start), camera: recordingCamera)
      }
    )
    if info.console != nil || info.player != nil {
      recordingInfo.save(info, inFolder: recordingFolder)
    }
  }
}
