import Testing

@testable import CaptivKit

@Test func videoModeNameListsEncodingResolutionAndFrameRate() {
  #expect(fast.name == "YUV 4:2:0, 1920×1080, 60 fps")
}

@Test func videoModeNameKeepsFractionalFrameRateInUsersLocale() {
  let mode = VideoMode(id: "ntsc", encoding: "MJPEG", width: 1280, height: 720, frameRate: 59.94)
  #expect(mode.name == "MJPEG, 1280×720, \(59.94.formatted()) fps")
}

@Test func videoModesDifferingOnlyInFrameRateHaveSameFormat() {
  #expect(fast.hasSameFormat(as: slow))
  #expect(!fast.hasSameFormat(as: small))
}

@Test func sampleVideoModesStartInFirstMode() {
  let modes = SampleVideoModes()
  #expect(modes.modes(ofInputID: "Capture Card").count == 3)
  #expect(modes.activeModeID(ofInputID: "Capture Card") == "1080p60")
}
