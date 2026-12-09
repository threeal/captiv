import CaptivDevices
import CaptivKit
import SwiftUI

@main
struct CaptivApp: App {
  @State private var audio = makeAudioModel()

  var body: some Scene {
    WindowGroup {
      ContentView(audio: audio)
    }
  }
}

/// Plays the Mac's real audio inputs, unless the UI tests list fake ones in `CAPTIV_AUDIO_INPUTS`.
private func makeAudioModel() -> AudioModel {
  if let list = ProcessInfo.processInfo.environment["CAPTIV_AUDIO_INPUTS"] {
    return AudioModel(inputs: StaticAudioInputs(list: list), playback: SilentAudioPlayback())
  }
  return AudioModel(inputs: AudioInputDiscovery(), playback: CaptureSession())
}
