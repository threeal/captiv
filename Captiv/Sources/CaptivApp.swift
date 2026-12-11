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
    .windowStyle(.hiddenTitleBar)
    .windowBackgroundDragBehavior(.enabled)
    .defaultSize(width: 960, height: 540)
  }
}

/// Plays the Mac's real audio inputs and keeps it awake, unless the UI tests list fake inputs in `CAPTIV_AUDIO_INPUTS`,
/// with microphone access allowed unless `CAPTIV_MICROPHONE_ACCESS` is `denied`.
private func makeAudioModel() -> AudioModel {
  let environment = ProcessInfo.processInfo.environment
  if let list = environment["CAPTIV_AUDIO_INPUTS"] {
    return AudioModel(
      inputs: StaticAudioInputs(list: list),
      playback: SilentAudioPlayback(),
      levels: FixedAudioLevel(decibels: -12),
      sleepBlocker: InertSleepBlocker(),
      access: FixedMicrophoneAccess(allowed: environment["CAPTIV_MICROPHONE_ACCESS"] != "denied")
    )
  }
  let session = CaptureSession()
  return AudioModel(
    inputs: AudioInputDiscovery(),
    playback: session,
    levels: session,
    sleepBlocker: ActivitySleepBlocker(),
    access: SystemMicrophoneAccess()
  )
}
