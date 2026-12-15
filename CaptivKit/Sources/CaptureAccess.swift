/// Asks whether Captiv may capture one kind of input, which macOS treats as camera access for video and microphone access for audio.
public protocol CaptureAccess {
  /// Whether access is allowed, without asking, or nil while the user hasn't been asked yet.
  func currentAccess() -> Bool?

  /// Asks the user for access the first time, and afterwards returns whether it's allowed without asking again.
  func requestAccess() async -> Bool
}

/// Always gives the same answer, without asking anyone.
public struct FixedCaptureAccess: CaptureAccess {
  private let allowed: Bool

  public init(allowed: Bool) {
    self.allowed = allowed
  }

  public func currentAccess() -> Bool? {
    allowed
  }

  public func requestAccess() async -> Bool {
    allowed
  }
}
