import Observation

/// Lists the audio inputs and plays the selected one until stopped, keeping the Mac awake while one plays and tracking its recent levels.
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

  /// The recent levels of the playing input, oldest first, each from 0 for silence to 1 for full scale.
  public private(set) var levels = Array(repeating: 0.0, count: levelCount)

  private let provider: any AudioInputProvider
  private let playback: any AudioPlayback
  private let levelSource: any AudioLevelSource
  private let sleepBlocker: any SleepBlocker

  public init(
    inputs provider: any AudioInputProvider,
    playback: any AudioPlayback,
    levels levelSource: any AudioLevelSource,
    sleepBlocker: any SleepBlocker
  ) {
    self.provider = provider
    self.playback = playback
    self.levelSource = levelSource
    self.sleepBlocker = sleepBlocker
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

  /// Plays the selected input and keeps the Mac awake while playing, or stops both.
  private func updatePlayback() {
    let playingID = isPlaying ? selectedInputID : nil
    playback.play(inputID: playingID)
    sleepBlocker.setBlocking(playingID != nil)
  }

  private func selectDefault() {
    let defaultID = provider.defaultInputID()
    select(inputs.contains { $0.id == defaultID } ? defaultID : inputs.first?.id)
  }
}
