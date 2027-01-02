import SwiftUI

/// A recording playing filling the window, on a ``FullWindowPage`` going back to the recordings: the console's movie as
/// the picture and the player's movie as the camera on it, or on an empty screen without the console's.
///
/// The camera moves by dragging it, and resizes by dragging its corners while the controls show, as on the monitor. The
/// levels of the console's sound and the player's microphone show at the top for each movie with sound, whether or not
/// the controls do, as they do on the monitor while recording. The controls hold a button playing or pausing, the time
/// played and the length, a slider moving through the recording, and, with both movies, buttons playing the camera and
/// microphone earlier or later. Space also plays or pauses, and the left and right arrow keys skip back and forward.
struct RecordingPlayerView: View {
  /// How often, in seconds, the time played and the slider follow playing.
  private static let refreshInterval = 0.25

  let player: RecordingPlayer
  let controls: ControlsVisibility
  let back: () -> Void

  @State private var drag: CameraDrag
  @State private var sliderHold: PositionSliderHold

  init(player: RecordingPlayer, controls: ControlsVisibility, back: @escaping () -> Void) {
    self.player = player
    self.controls = controls
    self.back = back
    _drag = State(initialValue: CameraDrag(place: player.placeCamera, controls: controls))
    _sliderHold = State(initialValue: PositionSliderHold(controls: controls, player: player))
  }

  var body: some View {
    FullWindowPage(controls: controls, backTitle: "Recordings", back: back) {
      pictures
    } overlay: {
      camera
      levels
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        .padding([.top, .horizontal], 12)
      if controls.isVisible {
        TimelineView(.periodic(from: .now, by: Self.refreshInterval)) { _ in
          transport
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 60)
        .transition(.opacity)
      }
    }
    .background {
      Group {
        Button("Play or Pause", action: player.togglePlaying)
          .keyboardShortcut(.space, modifiers: [])
        Button("Skip Backward", action: player.skipBackward)
          .keyboardShortcut(.leftArrow, modifiers: [])
        Button("Skip Forward", action: player.skipForward)
          .keyboardShortcut(.rightArrow, modifiers: [])
      }
      .opacity(0)
      .accessibilityHidden(true)
    }
    .task { await player.load() }
    .task {
      while !Task.isCancelled {
        player.update()
        try? await Task.sleep(for: .seconds(Self.refreshInterval))
      }
    }
  }

  /// The levels of the console's sound and the player's microphone, each while its movie has sound.
  private var levels: some View {
    HStack(spacing: TopBarLayout.spacing) {
      if player.hasConsoleSound {
        AudioLevelBadge(
          systemImage: "speaker.wave.2.fill", levels: player.consoleLevels, label: "Audio level",
          sample: player.sampleConsoleLevel)
      }
      if player.hasPlayerSound {
        AudioLevelBadge(
          systemImage: "mic.fill", levels: player.playerLevels, label: "Microphone level",
          sample: player.samplePlayerLevel)
      }
    }
  }

  /// The console's picture, or an empty screen without it, which the camera sits on.
  private var pictures: some View {
    Group {
      if player.consoleAspectRatio != nil {
        VideoPreviewView(preview: player.consolePreview)
      }
    }
    .ignoresSafeArea()
  }

  /// The camera placed on the screen, over the picture so dragging it doesn't drag the window.
  private var camera: some View {
    GeometryReader { proxy in
      if let cameraAspectRatio = player.cameraAspectRatio, let placement = player.cameraPlacement {
        PlacedCameraView(
          preview: player.playerPreview, placement: placement,
          picture: CameraPlacement.pictureFrame(
            aspectRatio: player.screenAspectRatio, in: proxy.size),
          aspectRatio: cameraAspectRatio, drag: drag, controls: controls)
      }
    }
    .ignoresSafeArea()
  }

  /// Playing or pausing, the time played out of the length, and moving through the recording.
  private var transport: some View {
    HStack(spacing: 12) {
      Button(
        player.showsPlaying ? "Pause" : "Play",
        systemImage: player.showsPlaying ? "pause.fill" : "play.fill",
        action: player.togglePlaying
      )
      .buttonStyle(.icon)
      Text("\(minutesAndSeconds(player.currentTime)) / \(minutesAndSeconds(player.length))")
        .monospacedDigit()
      Slider(
        value: Binding(get: { player.currentTime }, set: player.seek(to:)), in: 0...player.length,
        onEditingChanged: sliderHold.hold
      )
      .controlSize(.small)
      .accessibilityIdentifier("Position")
      if player.canShiftPlayer {
        playerShift
      }
    }
    .frame(maxWidth: 560)
    .overlayBadge()
    .padding(.horizontal, 24)
  }
}

extension RecordingPlayerView {
  /// How much earlier or later the player's movie plays, with buttons shifting it.
  private var playerShift: some View {
    HStack(spacing: 2) {
      Button(
        "Play Camera and Microphone Earlier", systemImage: "minus",
        action: player.shiftPlayerEarlier)
      Text(milliseconds(player.playerShift))
        .monospacedDigit()
        .frame(minWidth: 52)
      Button(
        "Play Camera and Microphone Later", systemImage: "plus", action: player.shiftPlayerLater)
    }
    .buttonStyle(.icon)
    .help("Shift the camera and microphone to line up with the console")
  }
}

/// The given number of seconds as whole milliseconds, signed unless 0, such as "-120 ms".
func milliseconds(_ seconds: TimeInterval) -> String {
  let milliseconds = Int((seconds * 1_000).rounded())
  return "\(milliseconds.formatted(.number.sign(strategy: .always(includingZero: false)))) ms"
}

/// The given number of seconds as minutes and seconds, such as "1:05".
func minutesAndSeconds(_ seconds: TimeInterval) -> String {
  Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
}
