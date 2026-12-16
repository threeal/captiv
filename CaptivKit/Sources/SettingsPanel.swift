import SwiftUI

/// The settings over the picture, grouped by the console's video and audio, then the player's camera and microphone,
/// then recording, scrolling when they don't fit.
///
/// Each group holds its input picker and the settings of its mode, or says why it can't play.
/// While recording, the settings are disabled, since the file keeps the inputs and modes it started with.
struct SettingsPanel: View {
  /// The Camera section of System Settings' Privacy & Security.
  private static let cameraSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
  )!

  /// The Microphone section of System Settings' Privacy & Security.
  private static let microphoneSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
  )!

  let model: CaptureModel

  var body: some View {
    Form {
      if model.audio.inputs.isEmpty && model.video.inputs.isEmpty {
        Section {
          Text("No capture device connected.")
        }
      }
      // Each section stays choosable while its access is denied, so its input plays as chosen once access is allowed.
      if model.canPickVideo {
        videoSection
      }
      if model.canPickAudio {
        audioSection
      }
      if model.canPickCamera {
        cameraSection
      }
      if model.canPickMicrophone {
        Section("Microphone") {
          if model.microphoneLacksAccess {
            AccessMessage(
              text: "Captiv needs microphone access to record your microphone.",
              settingsURL: Self.microphoneSettingsURL
            )
          }
          InputPicker(title: "Microphone input", selection: model.microphone)
          if let mode = model.selectedMicrophoneMode {
            // Stays showing the remembered mode while the microphone is disconnected, to be captured again once it
            // reconnects.
            AudioModePickers(
              identifierPrefix: "Microphone",
              mode: mode,
              sampleRates: model.microphoneSampleRates,
              channelCounts: model.microphoneChannelCounts,
              bitDepths: model.microphoneBitDepths,
              selectSampleRate: model.selectMicrophoneSampleRate,
              selectChannelCount: model.selectMicrophoneChannelCount,
              selectBitDepth: model.selectMicrophoneBitDepth
            )
            .disabled(model.microphone.missingInput != nil)
          }
        }
      }
      if model.canPickAudio || model.canPickVideo || model.canPickCamera || model.canPickMicrophone
      {
        recordingSection
      }
    }
    .formStyle(.grouped)
    .scrollContentBackground(.hidden)
    .glassEffect(in: .rect(cornerRadius: 24))
    .disabled(model.isRecording)
  }

  /// The player's camera, shown over the picture.
  private var cameraSection: some View {
    Section("Camera") {
      if model.cameraLacksAccess {
        AccessMessage(
          text: "Captiv needs camera access to show your camera.",
          settingsURL: Self.cameraSettingsURL
        )
      }
      InputPicker(title: "Camera input", selection: model.camera)
      // Mirroring only flips the camera's preview, so it applies only while a camera is selected.
      if model.camera.selectedID != nil {
        Toggle("Mirror", isOn: Binding(get: { model.mirrorsCamera }, set: model.mirrorCamera))
          .accessibilityIdentifier("Mirror camera")
      }
      if let mode = model.selectedCameraMode {
        // Stays showing the remembered mode while the camera is disconnected, to be shown again once it reconnects.
        VideoModePickers(
          identifierPrefix: "Camera",
          mode: mode,
          encodings: model.cameraEncodings,
          resolutions: model.cameraResolutions,
          frameRates: model.cameraFrameRates,
          selectEncoding: model.selectCameraEncoding,
          selectResolution: model.selectCameraResolution,
          selectFrameRate: model.selectCameraFrameRate
        )
        .disabled(model.camera.missingInput != nil)
      }
    }
  }

  private var videoSection: some View {
    Section("Video") {
      if model.videoLacksAccess {
        AccessMessage(
          text: "Captiv needs camera access to show the capture card's picture.",
          settingsURL: Self.cameraSettingsURL
        )
      }
      InputPicker(title: "Video input", selection: model.video)
      if let mode = model.selectedVideoMode {
        // Stays showing the remembered mode while the input is disconnected, to be played again once it reconnects.
        VideoModePickers(
          mode: mode,
          encodings: model.videoEncodings,
          resolutions: model.videoResolutions,
          frameRates: model.videoFrameRates,
          selectEncoding: model.selectVideoEncoding,
          selectResolution: model.selectVideoResolution,
          selectFrameRate: model.selectVideoFrameRate
        )
        .disabled(model.video.missingInput != nil)
      }
    }
  }

  private var audioSection: some View {
    Section("Audio") {
      if model.audioLacksAccess {
        AccessMessage(
          text: "Captiv needs microphone access to play the capture card's audio.",
          settingsURL: Self.microphoneSettingsURL
        )
      }
      InputPicker(title: "Audio input", selection: model.audio)
      if let mode = model.selectedAudioMode {
        // Stays showing the remembered mode while the input is disconnected, to be played again once it reconnects.
        AudioModePickers(
          mode: mode,
          sampleRates: model.audioSampleRates,
          channelCounts: model.audioChannelCounts,
          bitDepths: model.audioBitDepths,
          selectSampleRate: model.selectAudioSampleRate,
          selectChannelCount: model.selectAudioChannelCount,
          selectBitDepth: model.selectAudioBitDepth
        )
        .disabled(model.audio.missingInput != nil)
      }
    }
  }

  private var recordingSection: some View {
    Section("Recording") {
      LabeledContent("Quality") {
        HStack {
          Slider(value: Bindable(model).recordingQualitySliderValue, in: 0...100)
            .accessibilityLabel("Quality")
          Text("\(model.recordingQuality)")
            .monospacedDigit()
            .frame(minWidth: 28, alignment: .trailing)
            .accessibilityIdentifier("Quality value")
        }
      }
    }
  }
}

/// A picker of one kind of input, or none.
///
/// While the selected input is disconnected, it stays listed last as a disabled entry noting so, showing which one it
/// waits for.
private struct InputPicker: View {
  let title: String
  let selection: InputSelection

  var body: some View {
    Picker(title, selection: Binding(get: { selection.selectedID }, set: { selection.select($0) }))
    {
      Text("None").tag(String?.none)
      Divider()
      ForEach(selection.pickableInputs) { input in
        Text(selection.pickerName(of: input))
          .tag(Optional(input.id))
          .selectionDisabled(input.id == selection.missingInput?.id)
      }
    }
    .accessibilityIdentifier(title)
  }
}

/// Pickers of a video mode's encoding, then resolution, then frame rate, each listing only what the choices before it
/// offer.
private struct VideoModePickers: View {
  /// Comes before each picker's accessibility identifier, telling apart pickers of different sources, if given.
  var identifierPrefix: String?

  let mode: VideoMode
  let encodings: [String]
  let resolutions: [VideoResolution]
  let frameRates: [Double]
  let selectEncoding: @MainActor (String) -> Void
  let selectResolution: @MainActor (VideoResolution) -> Void
  let selectFrameRate: @MainActor (Double) -> Void

  var body: some View {
    Picker("Encoding", selection: Binding(get: { mode.encoding }, set: selectEncoding)) {
      ForEach(encodings, id: \.self) { encoding in
        Text(encoding).tag(encoding)
      }
    }
    .accessibilityIdentifier(identifier("Encoding"))
    Picker("Resolution", selection: Binding(get: { mode.resolution }, set: selectResolution)) {
      ForEach(resolutions, id: \.self) { resolution in
        Text(resolution.name).tag(resolution)
      }
    }
    .accessibilityIdentifier(identifier("Resolution"))
    Picker("Frame rate", selection: Binding(get: { mode.frameRate }, set: selectFrameRate)) {
      ForEach(frameRates, id: \.self) { frameRate in
        Text(VideoMode.frameRateName(frameRate)).tag(frameRate)
      }
    }
    .accessibilityIdentifier(identifier("Frame rate"))
  }

  /// The given picker's identifier, after the prefix, such as "Camera frame rate", if there is one.
  private func identifier(_ name: String) -> String {
    identifierPrefix.map { "\($0) \(name.lowercased())" } ?? name
  }
}

/// Pickers of the selected audio mode's sample rate, then number of channels, then bit depth, each listing only what
/// the choices before it offer.
private struct AudioModePickers: View {
  /// Comes before each picker's accessibility identifier, telling apart pickers of different sources, if given.
  var identifierPrefix: String?

  let mode: AudioMode
  let sampleRates: [Double]
  let channelCounts: [Int]
  let bitDepths: [Int]
  let selectSampleRate: @MainActor (Double) -> Void
  let selectChannelCount: @MainActor (Int) -> Void
  let selectBitDepth: @MainActor (Int) -> Void

  var body: some View {
    Picker("Sample rate", selection: Binding(get: { mode.sampleRate }, set: selectSampleRate)) {
      ForEach(sampleRates, id: \.self) { sampleRate in
        Text(AudioMode.sampleRateName(sampleRate)).tag(sampleRate)
      }
    }
    .accessibilityIdentifier(identifier("Sample rate"))
    Picker("Channels", selection: Binding(get: { mode.channelCount }, set: selectChannelCount)) {
      ForEach(channelCounts, id: \.self) { channelCount in
        Text(AudioMode.channelCountName(channelCount)).tag(channelCount)
      }
    }
    .accessibilityIdentifier(identifier("Channels"))
    Picker("Bit depth", selection: Binding(get: { mode.bitDepth }, set: selectBitDepth)) {
      ForEach(bitDepths, id: \.self) { bitDepth in
        Text(AudioMode.bitDepthName(bitDepth)).tag(bitDepth)
      }
    }
    .accessibilityIdentifier(identifier("Bit depth"))
  }

  private func identifier(_ name: String) -> String {
    identifierPrefix.map { "\($0) \(name.lowercased())" } ?? name
  }
}

/// Says which access Captiv needs, with a link to where it's allowed.
private struct AccessMessage: View {
  let text: String
  let settingsURL: URL

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(text)
      Link("Open Privacy & Security Settings", destination: settingsURL)
    }
  }
}
