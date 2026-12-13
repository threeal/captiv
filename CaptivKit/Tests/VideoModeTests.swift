import Testing

@testable import CaptivKit

@Test func videoResolutionNameListsWidthAndHeight() {
  #expect(fast.resolution.name == "1920×1080")
}

@Test func frameRateNameKeepsFractionalRateInUsersLocale() {
  #expect(VideoMode.frameRateName(60) == "60 fps")
  #expect(VideoMode.frameRateName(59.94) == "\(59.94.formatted()) fps")
}

@Test func sampleVideoModesStartInFirstMode() {
  let modes = SampleVideoModes()
  #expect(modes.modes(ofInputID: "Capture Card").count == 5)
  #expect(modes.activeModeID(ofInputID: "Capture Card") == "1080p60")
}

@Test func audioModeNameListsRateChannelsAndBitDepth() {
  #expect(stereo.name == "48 kHz, stereo, 16-bit")
  #expect(mono.name == "\(44.1.formatted()) kHz, mono, 32-bit")
  let surround = AudioMode(id: "surround", sampleRate: 48000, channelCount: 6, bitDepth: 24)
  #expect(surround.name == "48 kHz, 6 channels, 24-bit")
}

@Test func sampleAudioModesStartInFirstMode() {
  let modes = SampleAudioModes()
  #expect(modes.modes(ofInputID: "Capture Card").count == 2)
  #expect(modes.activeModeID(ofInputID: "Capture Card") == "48k")
}

@Test func closestModeTakesFasterOfTwoEquallyNearFrameRates() {
  let modes = [50.0, 60.0].map { rate in
    VideoMode(id: "\(rate)", encoding: "MJPEG", width: 1280, height: 720, frameRate: rate)
  }
  let closest = modes.closest(
    encoding: "MJPEG", resolution: VideoResolution(width: 1280, height: 720), frameRate: 55)
  #expect(closest?.frameRate == 60)
}
