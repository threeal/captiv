import SwiftUI

/// The app's only screen, which picks the audio input to play and stops or resumes it.
public struct ContentView: View {
  private let audio: AudioModel

  public init(audio: AudioModel) {
    self.audio = audio
  }

  public var body: some View {
    Group {
      if audio.inputs.isEmpty {
        Text("No capture device connected.")
      } else {
        HStack(spacing: 12) {
          Group {
            if audio.isPlaying {
              Button("Stop", systemImage: "stop.fill") { audio.setPlaying(false) }
            } else {
              Button("Play", systemImage: "play.fill") { audio.setPlaying(true) }
            }
          }
          .labelStyle(.iconOnly)
          Picker(
            "Audio input",
            selection: Binding(get: { audio.selectedInputID }, set: { audio.select($0) })
          ) {
            ForEach(audio.inputs) { input in
              Text(input.name).tag(Optional(input.id))
            }
          }
          .fixedSize()
          AudioLevelView(audio: audio)
        }
      }
    }
    .padding()
    .task {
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
      sleepBlocker: InertSleepBlocker()
    )
  )
}
