/// Asks whether Captiv may capture one kind of input, which macOS treats as camera access for video and microphone access for audio.
public protocol CaptureAccess {
  /// Asks the user for access the first time, and afterwards returns whether it's allowed without asking again.
  func requestAccess() async -> Bool
}

/// Always gives the same answer, without asking anyone.
public struct FixedCaptureAccess: CaptureAccess {
  private let allowed: Bool

  public init(allowed: Bool) {
    self.allowed = allowed
  }

  public func requestAccess() async -> Bool {
    allowed
  }
}
