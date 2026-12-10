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

/// Plays the Mac's real audio inputs and keeps it awake, unless the UI tests list fake inputs in `CAPTIV_AUDIO_INPUTS`.
private func makeAudioModel() -> AudioModel {
  if let list = ProcessInfo.processInfo.environment["CAPTIV_AUDIO_INPUTS"] {
    return AudioModel(
      inputs: StaticAudioInputs(list: list),
      playback: SilentAudioPlayback(),
      levels: FixedAudioLevel(decibels: -12),
      sleepBlocker: InertSleepBlocker()
    )
  }
  let session = CaptureSession()
  return AudioModel(
    inputs: AudioInputDiscovery(),
    playback: session,
    levels: session,
    sleepBlocker: ActivitySleepBlocker()
  )
}
