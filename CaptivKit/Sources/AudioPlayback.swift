/// Plays an audio input through the Mac's output.
public protocol AudioPlayback {
  /// Plays the input with the given ID, or stops playing when it's nil.
  func play(inputID: String?)
}

/// Plays nothing, whatever input is given.
public struct SilentAudioPlayback: AudioPlayback {
  public init() {}

  public func play(inputID: String?) {}
}
