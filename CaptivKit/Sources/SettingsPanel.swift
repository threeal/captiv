import SwiftUI

/// The settings over the picture, grouped by source, then the camera, then recording, scrolling when they don't fit.
///
/// Each source's group holds its input picker and the settings of its mode, or says why it can't play.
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
      videoSection
      audioSection
      if model.canShowCamera {
        Section("Camera") {
          InputPicker(title: "Camera", selection: model.camera)
        }
      }
      if model.canPlayAudio || model.canPlayVideo {
        recordingSection
      }
    }
    .formStyle(.grouped)
    .scrollContentBackground(.hidden)
    .glassEffect(in: .rect(cornerRadius: 24))
    .disabled(model.isRecording)
  }

  @ViewBuilder private var videoSection: some View {
    if model.hasCameraAccess == false {
      Section("Video") {
        AccessMessage(
          text: "Captiv needs camera access to show the capture card's picture.",
          settingsURL: Self.cameraSettingsURL
        )
      }
    } else if model.canPlayVideo {
      Section("Video") {
        InputPicker(title: "Video input", selection: model.video)
        if model.selectedVideoMode != nil {
          // Stays showing the remembered mode while the input is disconnected, to be played again once it reconnects.
          VideoModePickers(model: model)
            .disabled(model.video.missingInput != nil)
        }
      }
    }
  }

  @ViewBuilder private var audioSection: some View {
    if model.hasMicrophoneAccess == false {
      Section("Audio") {
        AccessMessage(
          text: "Captiv needs microphone access to play the capture card's audio.",
          settingsURL: Self.microphoneSettingsURL
        )
      }
    } else if model.canPlayAudio {
      Section("Audio") {
        InputPicker(title: "Audio input", selection: model.audio)
        if model.selectedAudioMode != nil {
          // Stays showing the remembered mode while the input is disconnected, to be played again once it reconnects.
          AudioModePickers(model: model)
            .disabled(model.audio.missingInput != nil)
        }
        if model.audio.availableID != nil {
          LabeledContent("Level") {
            AudioLevelView(model: model)
          }
        }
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

/// Pickers of the selected video mode's encoding, then resolution, then frame rate, each listing only what the choices
/// before it offer.
private struct VideoModePickers: View {
  let model: CaptureModel

  var body: some View {
    Picker(
      "Encoding",
      selection: Binding(
        get: { model.selectedVideoMode?.encoding }, set: { $0.map(model.selectVideoEncoding) })
    ) {
      ForEach(model.videoEncodings, id: \.self) { encoding in
        Text(encoding).tag(Optional(encoding))
      }
    }
    .accessibilityIdentifier("Encoding")
    Picker(
      "Resolution",
      selection: Binding(
        get: { model.selectedVideoMode?.resolution }, set: { $0.map(model.selectVideoResolution) })
    ) {
      ForEach(model.videoResolutions, id: \.self) { resolution in
        Text(resolution.name).tag(Optional(resolution))
      }
    }
    .accessibilityIdentifier("Resolution")
    Picker(
      "Frame rate",
      selection: Binding(
        get: { model.selectedVideoMode?.frameRate }, set: { $0.map(model.selectVideoFrameRate) })
    ) {
      ForEach(model.videoFrameRates, id: \.self) { frameRate in
        Text(VideoMode.frameRateName(frameRate)).tag(Optional(frameRate))
      }
    }
    .accessibilityIdentifier("Frame rate")
  }
}

/// Pickers of the selected audio mode's sample rate, then number of channels, then bit depth, each listing only what
/// the choices before it offer.
private struct AudioModePickers: View {
  let model: CaptureModel

  var body: some View {
    Picker(
      "Sample rate",
      selection: Binding(
        get: { model.selectedAudioMode?.sampleRate }, set: { $0.map(model.selectAudioSampleRate) })
    ) {
      ForEach(model.audioSampleRates, id: \.self) { sampleRate in
        Text(AudioMode.sampleRateName(sampleRate)).tag(Optional(sampleRate))
      }
    }
    .accessibilityIdentifier("Sample rate")
    Picker(
      "Channels",
      selection: Binding(
        get: { model.selectedAudioMode?.channelCount },
        set: { $0.map(model.selectAudioChannelCount) })
    ) {
      ForEach(model.audioChannelCounts, id: \.self) { channelCount in
        Text(AudioMode.channelCountName(channelCount)).tag(Optional(channelCount))
      }
    }
    .accessibilityIdentifier("Channels")
    Picker(
      "Bit depth",
      selection: Binding(
        get: { model.selectedAudioMode?.bitDepth }, set: { $0.map(model.selectAudioBitDepth) })
    ) {
      ForEach(model.audioBitDepths, id: \.self) { bitDepth in
        Text(AudioMode.bitDepthName(bitDepth)).tag(Optional(bitDepth))
      }
    }
    .accessibilityIdentifier("Bit depth")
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
