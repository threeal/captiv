import SwiftUI

/// The app's only screen: the video input's picture filling the window, with the controls floating near its bottom,
/// and messages in its center when there's nothing to capture or access is denied.
public struct ContentView: View {
  /// The Camera section of System Settings' Privacy & Security.
  private static let cameraSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
  )!

  /// The Microphone section of System Settings' Privacy & Security.
  private static let microphoneSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
  )!

  private let model: CaptureModel

  public init(model: CaptureModel) {
    self.model = model
  }

  public var body: some View {
    ZStack {
      Color.black
        .ignoresSafeArea()
      VideoPreviewView(preview: model.preview)
        .ignoresSafeArea()
      VStack(spacing: 24) {
        if model.hasCameraAccess == false {
          AccessMessage(
            text: "Captiv needs camera access to show the capture card's picture.",
            settingsURL: Self.cameraSettingsURL
          )
        }
        if model.hasMicrophoneAccess == false {
          AccessMessage(
            text: "Captiv needs microphone access to play the capture card's audio.",
            settingsURL: Self.microphoneSettingsURL
          )
        }
        if model.audio.inputs.isEmpty && model.video.inputs.isEmpty {
          Text("No capture device connected.")
        }
      }
      if model.canPlayAudio || model.canPlayVideo {
        ControlPanel(model: model)
          .frame(maxHeight: .infinity, alignment: .bottom)
          .padding([.horizontal, .bottom], 24)
      }
    }
    .frame(minWidth: 480, minHeight: 270)
    .environment(\.colorScheme, .dark)
    .task {
      await model.checkAccess()
      model.refresh()
      await model.watchInputs()
    }
  }
}

/// Says which access Captiv needs, with a link to where it's allowed.
private struct AccessMessage: View {
  let text: String
  let settingsURL: URL

  var body: some View {
    VStack(spacing: 8) {
      Text(text)
      Link("Open Privacy & Security Settings", destination: settingsURL)
    }
  }
}

#Preview {
  ContentView(
    model: CaptureModel(
      audioInputs: StaticCaptureInputs(list: "Capture Card,MacBook Air Microphone"),
      videoInputs: StaticCaptureInputs(list: "Capture Card,FaceTime HD Camera"),
      videoModes: SampleVideoModes(),
      playback: SilentCapturePlayback(),
      preview: BlankVideoPreview(),
      levels: FixedAudioLevel(decibels: -12),
      sleepBlocker: InertSleepBlocker(),
      microphoneAccess: FixedCaptureAccess(allowed: true),
      cameraAccess: FixedCaptureAccess(allowed: true)
    )
  )
}
