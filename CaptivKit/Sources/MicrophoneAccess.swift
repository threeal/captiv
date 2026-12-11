/// Asks whether Captiv may capture audio, which macOS treats as microphone access for any audio input.
public protocol MicrophoneAccess {
  /// Asks the user for access the first time, and afterwards returns whether it's allowed without asking again.
  func requestAccess() async -> Bool
}

/// Always gives the same answer, without asking anyone.
public struct FixedMicrophoneAccess: MicrophoneAccess {
  private let allowed: Bool

  public init(allowed: Bool) {
    self.allowed = allowed
  }

  public func requestAccess() async -> Bool {
    allowed
  }
}
