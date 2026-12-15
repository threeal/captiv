import SwiftUI

/// The page where the inputs are chosen before monitoring them, with Start in the toolbar.
///
/// Start asks for camera and microphone access, which macOS does only the first time. Whenever something selected
/// still lacks it, Start says so, offering to open System Settings where it's allowed, or to start anyway.
///
/// The settings are grouped by the console's video and audio, then the player's camera and microphone, then recording,
/// in a column of limited width in the middle of the window, scrolling when they don't fit. Each group holds its input
/// picker and its mode, choosable even while its access isn't allowed.
struct CaptureSetupView: View {
  /// The Camera section of System Settings' Privacy & Security.
  private static let cameraSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
  )!

  /// The Microphone section of System Settings' Privacy & Security.
  private static let microphoneSettingsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
  )!

  /// How wide, in points, the settings' column grows at most.
  private static let maxColumnWidth: CGFloat = 640

  let model: CaptureModel

  /// How wide the page is, to keep the settings' column in its middle.
  @State private var width: CGFloat = 0

  /// Whether Start is waiting on whether to start without access that something selected lacks.
  @State private var confirmingStart = false

  @Environment(\.openURL) private var openURL

  var body: some View {
    Form {
      if model.audio.inputs.isEmpty && model.video.inputs.isEmpty {
        Section {
          Label("No capture device is connected.", systemImage: "cable.connector.slash")
        }
      }
      // Each kind stays choosable while its access isn't allowed, so it plays once allowed.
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
        microphoneSection
      }
      if model.canPickAudio || model.canPickVideo || model.canPickCamera || model.canPickMicrophone
      {
        recordingSection
      }
    }
    .formStyle(.grouped)
    // Stays at the top as the inputs are listed after the page shows, adding sections above what was there.
    .defaultScrollAnchor(.top)
    // Narrows the column from both sides, rather than the scrolling view, so it scrolls from anywhere on the page.
    .contentMargins(
      .horizontal, max((width - Self.maxColumnWidth) / 2, 0), for: .scrollContent
    )
    .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button("Start", systemImage: "play.fill", action: start)
          .labelStyle(.titleAndIcon)
          .buttonStyle(.glassProminent)
          .keyboardShortcut(.defaultAction)
      }
    }
    .alert(accessAlertTitle, isPresented: $confirmingStart) {
      Button("Open System Settings") {
        openURL(lacksCameraAccess ? Self.cameraSettingsURL : Self.microphoneSettingsURL)
      }
      Button("Start Anyway", action: model.startMonitoring)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Inputs that need it won't play or record until it's allowed in System Settings.")
    }
  }

  /// Asks for the access the selected inputs need, then starts monitoring, or first says what's selected without it.
  private func start() {
    Task {
      await model.checkAccess()
      if lacksCameraAccess || lacksMicrophoneAccess {
        confirmingStart = true
      } else {
        model.startMonitoring()
      }
    }
  }

  /// Whether the selected video input or camera lacks camera access.
  private var lacksCameraAccess: Bool {
    model.videoLacksAccess || model.cameraLacksAccess
  }

  /// Whether the selected audio input or microphone lacks microphone access.
  private var lacksMicrophoneAccess: Bool {
    model.audioLacksAccess || model.microphoneLacksAccess
  }

  /// Which access the selected inputs lack, such as "No camera or microphone access".
  private var accessAlertTitle: String {
    let lacking = [lacksCameraAccess ? "camera" : nil, lacksMicrophoneAccess ? "microphone" : nil]
    return "No \(lacking.compactMap(\.self).joined(separator: " or ")) access"
  }

  private var videoSection: some View {
    Section {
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
    } header: {
      Label("Video", systemImage: "tv")
    }
  }

  private var audioSection: some View {
    Section {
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
    } header: {
      Label("Audio", systemImage: "speaker.wave.2")
    }
  }

  /// The player's camera, shown over the picture.
  private var cameraSection: some View {
    Section {
      InputPicker(title: "Camera input", selection: model.camera)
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
      if model.camera.selectedID != nil {
        Toggle("Mirror", isOn: Binding(get: { model.mirrorsCamera }, set: model.mirrorCamera))
          .accessibilityIdentifier("Mirror camera")
      }
    } header: {
      Label("Camera", systemImage: "web.camera")
    }
  }

  /// The player's microphone, recorded along with the camera.
  private var microphoneSection: some View {
    Section {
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
    } header: {
      Label("Microphone", systemImage: "mic")
    }
  }

  private var recordingSection: some View {
    Section {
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
    } header: {
      Label("Recording", systemImage: "record.circle")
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

/// Pickers of a video mode's encoding, then resolution, then frame rate, side by side in one row, each listing only what
/// the choices before it offer.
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
    LabeledContent("Mode") {
      HStack {
        pickers
          .labelsHidden()
          .fixedSize()
      }
    }
  }

  @ViewBuilder private var pickers: some View {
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

/// Pickers of the selected audio mode's sample rate, then number of channels, then bit depth, side by side in one row,
/// each listing only what the choices before it offer.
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
    LabeledContent("Mode") {
      HStack {
        pickers
          .labelsHidden()
          .fixedSize()
      }
    }
  }

  @ViewBuilder private var pickers: some View {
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
