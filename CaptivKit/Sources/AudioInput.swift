/// An audio input the Mac can capture from, such as a capture card or a microphone.
public struct AudioInput: Equatable, Identifiable {
  public let id: String
  public let name: String

  public init(id: String, name: String) {
    self.id = id
    self.name = name
  }
}

/// Lists the audio inputs that can be played.
public protocol AudioInputProvider {
  /// The available audio inputs.
  func inputs() -> [AudioInput]

  /// The ID of the system's default audio input, if there is one.
  func defaultInputID() -> String?

  /// A stream that yields whenever an audio input connects or disconnects.
  func changes() -> AsyncStream<Void>
}

/// Audio inputs given as a comma-separated list of names, each also used as its ID, with no default and no changes.
public struct StaticAudioInputs: AudioInputProvider {
  private let names: [String]

  public init(list: String) {
    names = list.split(separator: ",").map(String.init)
  }

  public func inputs() -> [AudioInput] {
    names.map { AudioInput(id: $0, name: $0) }
  }

  public func defaultInputID() -> String? {
    nil
  }

  public func changes() -> AsyncStream<Void> {
    AsyncStream { $0.finish() }
  }
}
