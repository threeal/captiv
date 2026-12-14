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

@Test func audioModePartNamesReadAsPickersShowThem() {
  #expect(AudioMode.sampleRateName(48000) == "48 kHz")
  #expect(AudioMode.sampleRateName(44100) == "\(44.1.formatted()) kHz")
  #expect(AudioMode.channelCountName(1) == "Mono")
  #expect(AudioMode.channelCountName(2) == "Stereo")
  #expect(AudioMode.channelCountName(6) == "6 channels")
  #expect(AudioMode.bitDepthName(24) == "24-bit")
}

@Test func closestAudioModeTakesHigherOfTwoEquallyNearValues() {
  let modes = [
    AudioMode(id: "mono", sampleRate: 48000, channelCount: 1, bitDepth: 16),
    AudioMode(id: "16", sampleRate: 48000, channelCount: 3, bitDepth: 16),
    AudioMode(id: "32", sampleRate: 48000, channelCount: 3, bitDepth: 32),
  ]
  #expect(modes.closest(sampleRate: 48000, channelCount: 2, bitDepth: 24)?.id == "32")
  #expect(modes.closest(sampleRate: 44100, channelCount: 2, bitDepth: 24) == nil)
}

@Test func sampleAudioModesStartInFirstMode() {
  let modes = SampleAudioModes()
  #expect(modes.modes(ofInputID: "Capture Card").count == 4)
  #expect(modes.activeModeID(ofInputID: "Capture Card") == "48k-stereo-16")
}

@Test func closestModeTakesFasterOfTwoEquallyNearFrameRates() {
  let modes = [50.0, 60.0].map { rate in
    VideoMode(id: "\(rate)", encoding: "MJPEG", width: 1280, height: 720, frameRate: rate)
  }
  let closest = modes.closest(
    encoding: "MJPEG", resolution: VideoResolution(width: 1280, height: 720), frameRate: 55)
  #expect(closest?.frameRate == 60)
}
