/// A device the Mac can capture from, such as a capture card's video or audio, a camera, or a microphone.
public struct CaptureInput: Equatable, Identifiable {
  public let id: String
  public let name: String

  public init(id: String, name: String) {
    self.id = id
    self.name = name
  }
}

/// Lists the capture inputs of one kind, audio or video.
public protocol CaptureInputProvider {
  /// The available inputs.
  func inputs() -> [CaptureInput]

  /// The ID of the system's default input, if there is one.
  func defaultInputID() -> String?

  /// A stream that yields whenever an input connects or disconnects.
  func changes() -> AsyncStream<Void>
}

/// Inputs given as a comma-separated list of names, each also used as its ID, with no default and no changes.
public struct StaticCaptureInputs: CaptureInputProvider {
  private let names: [String]

  public init(list: String) {
    names = list.split(separator: ",").map(String.init)
  }

  public func inputs() -> [CaptureInput] {
    names.map { CaptureInput(id: $0, name: $0) }
  }

  public func defaultInputID() -> String? {
    nil
  }

  public func changes() -> AsyncStream<Void> {
    AsyncStream { $0.finish() }
  }
}
