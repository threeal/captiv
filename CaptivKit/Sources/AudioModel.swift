import Observation

/// Lists the audio inputs and plays the selected one, keeping the Mac awake while one plays.
@Observable
public final class AudioModel {
  public private(set) var inputs: [AudioInput] = []
  public private(set) var selectedInputID: String?

  private let provider: any AudioInputProvider
  private let playback: any AudioPlayback
  private let sleepBlocker: any SleepBlocker

  public init(
    inputs provider: any AudioInputProvider,
    playback: any AudioPlayback,
    sleepBlocker: any SleepBlocker
  ) {
    self.provider = provider
    self.playback = playback
    self.sleepBlocker = sleepBlocker
  }

  /// Lists the inputs again and plays the default one, or the first one when the default isn't listed.
  public func refresh() {
    inputs = provider.inputs()
    let defaultID = provider.defaultInputID()
    select(inputs.contains { $0.id == defaultID } ? defaultID : inputs.first?.id)
  }

  /// Plays the input with the given ID and keeps the Mac awake, or stops both when it's nil.
  public func select(_ inputID: String?) {
    selectedInputID = inputID
    playback.play(inputID: inputID)
    sleepBlocker.setBlocking(inputID != nil)
  }
}
