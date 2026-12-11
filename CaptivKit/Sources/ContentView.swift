import SwiftUI

/// The app's only screen: a black viewer filling the window, with the controls floating near its bottom,
/// or a message in its center when there's no input to play or microphone access is denied.
public struct ContentView: View {
  /// The Microphone section of System Settings' Privacy & Security.
  private static let microphoneSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
  )!

  private let audio: AudioModel

  public init(audio: AudioModel) {
    self.audio = audio
  }

  public var body: some View {
    ZStack {
      Color.black
        .ignoresSafeArea()
      if audio.hasMicrophoneAccess == false {
        VStack(spacing: 8) {
          Text("Captiv needs microphone access to play the capture card's audio.")
          Link("Open Privacy & Security Settings", destination: Self.microphoneSettingsURL)
        }
      } else if audio.inputs.isEmpty {
        Text("No capture device connected.")
      } else {
        ControlPanel(audio: audio)
          .frame(maxHeight: .infinity, alignment: .bottom)
          .padding(.bottom, 24)
      }
    }
    .frame(minWidth: 480, minHeight: 270)
    .environment(\.colorScheme, .dark)
    .task {
      await audio.checkAccess()
      audio.refresh()
      await audio.watchInputs()
    }
  }
}

#Preview {
  ContentView(
    audio: AudioModel(
      inputs: StaticAudioInputs(list: "Capture Card,MacBook Air Microphone"),
      playback: SilentAudioPlayback(),
      levels: FixedAudioLevel(decibels: -12),
      sleepBlocker: InertSleepBlocker(),
      access: FixedMicrophoneAccess(allowed: true)
    )
  )
}
