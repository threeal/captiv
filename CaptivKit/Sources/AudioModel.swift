import Observation

/// Lists the audio inputs and plays the selected one until stopped, keeping the Mac awake while one plays and tracking its recent levels.
///
/// Nothing plays until ``checkAccess()`` finds microphone access allowed.
@Observable
public final class AudioModel {
  /// How many recent levels ``levels`` keeps.
  static let levelCount = 24

  /// The level, in dB, shown as silence; anything quieter is shown the same.
  static let silentDecibels: Float = -50

  public private(set) var inputs: [AudioInput] = []
  public private(set) var selectedInputID: String?

  /// Whether the selected input plays, which it does from launch until stopped.
  public private(set) var isPlaying = true

  /// Whether microphone access is allowed, or nil until ``checkAccess()`` has asked.
  public private(set) var hasMicrophoneAccess: Bool?

  /// The recent levels of the playing input, oldest first, each from 0 for silence to 1 for full scale.
  public private(set) var levels = Array(repeating: 0.0, count: levelCount)

  /// The input last handed to playback, so playback is only told when that changes.
  private var playingInputID: String?

  private let provider: any AudioInputProvider
  private let playback: any AudioPlayback
  private let levelSource: any AudioLevelSource
  private let sleepBlocker: any SleepBlocker
  private let access: any MicrophoneAccess

  public init(
    inputs provider: any AudioInputProvider,
    playback: any AudioPlayback,
    levels levelSource: any AudioLevelSource,
    sleepBlocker: any SleepBlocker,
    access: any MicrophoneAccess
  ) {
    self.provider = provider
    self.playback = playback
    self.levelSource = levelSource
    self.sleepBlocker = sleepBlocker
    self.access = access
  }

  /// Asks for microphone access, then plays or stops the selected input to match the answer.
  ///
  /// The user is only asked the first time. Afterwards, the answer stays the same until Captiv is reopened, since macOS has it reopened whenever its microphone access changes in System Settings.
  public func checkAccess() async {
    hasMicrophoneAccess = await access.requestAccess()
    updatePlayback()
  }

  /// Lists the inputs again and selects the default one, or the first one when the default isn't listed.
  public func refresh() {
    inputs = provider.inputs()
    selectDefault()
  }

  /// Lists the inputs again each time one connects or disconnects, until the calling task is cancelled.
  ///
  /// The selected input stays selected while it's still listed. Once it's gone, the default one is selected instead, as in ``refresh()``.
  public func watchInputs() async {
    for await _ in provider.changes() {
      inputs = provider.inputs()
      if !inputs.contains(where: { $0.id == selectedInputID }) {
        selectDefault()
      }
    }
  }

  /// Selects the input with the given ID, or none when it's nil, and plays it unless stopped.
  public func select(_ inputID: String?) {
    selectedInputID = inputID
    updatePlayback()
  }

  /// Resumes playing the selected input, or stops it while keeping it selected.
  public func setPlaying(_ playing: Bool) {
    isPlaying = playing
    updatePlayback()
  }

  /// Reads the playing input's level now, adding it to ``levels`` and dropping the oldest.
  public func sampleLevel() {
    let decibels = levelSource.level() ?? Self.silentDecibels
    let level = Double(1 - min(max(decibels / Self.silentDecibels, 0), 1))
    levels = Array(levels.dropFirst()) + [level]
  }

  /// Plays the selected input and keeps the Mac awake while playing with microphone access, or stops both.
  private func updatePlayback() {
    let inputID = isPlaying && hasMicrophoneAccess == true ? selectedInputID : nil
    guard inputID != playingInputID else { return }
    playingInputID = inputID
    playback.play(inputID: inputID)
    sleepBlocker.setBlocking(inputID != nil)
  }

  private func selectDefault() {
    let defaultID = provider.defaultInputID()
    select(inputs.contains { $0.id == defaultID } ? defaultID : inputs.first?.id)
  }
}
