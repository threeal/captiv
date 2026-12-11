import Testing

@testable import CaptivKit

@Test func fixedMicrophoneAccessGivesItsAnswer() async {
  #expect(await FixedMicrophoneAccess(allowed: true).requestAccess())
  #expect(!(await FixedMicrophoneAccess(allowed: false).requestAccess()))
}
