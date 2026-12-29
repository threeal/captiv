import SwiftUI

/// A recording playing filling the window, on a ``FullWindowPage`` going back to the recordings: the console's movie as
/// the picture and the player's movie as the camera on it, or filling the window without the console's.
///
/// The levels of the console's sound and the player's microphone show at the top for each movie with sound, whether or
/// not the controls do, as they do on the monitor while recording. The controls hold a button playing or pausing, the
/// time played and the length, and a slider moving through the recording. Space also plays or pauses, and the left and
/// right arrow keys skip back and forward.
struct RecordingPlayerView: View {
  /// How often, in seconds, the time played and the slider follow playing.
  private static let refreshInterval = 0.25

  let player: RecordingPlayer
  let controls: ControlsVisibility
  let back: () -> Void

  var body: some View {
    FullWindowPage(controls: controls, backTitle: "Recordings", back: back) {
      pictures
    } overlay: {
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

  /// The console's picture with the camera on it, or the camera alone filling the window.
  private var pictures: some View {
    GeometryReader { proxy in
      if let consoleAspectRatio = player.consoleAspectRatio {
        VideoPreviewView(preview: player.consolePreview)
        if let cameraAspectRatio = player.cameraAspectRatio, let placement = player.cameraPlacement
        {
          let picture = CameraPlacement.pictureFrame(
            aspectRatio: consoleAspectRatio, in: proxy.size)
          let frame = placement.frame(in: picture, aspectRatio: cameraAspectRatio)
          VideoPreviewView(preview: player.playerPreview)
            .clipShape(.rect(cornerRadius: 12))
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
        }
      } else if let cameraAspectRatio = player.cameraAspectRatio {
        VideoPreviewView(preview: player.playerPreview)
          .aspectRatio(cameraAspectRatio, contentMode: .fit)
          .frame(width: proxy.size.width, height: proxy.size.height)
      }
    }
    .ignoresSafeArea()
  }

  /// Playing or pausing, the time played out of the length, and moving through the recording.
  private var transport: some View {
    HStack(spacing: 12) {
      Button(
        player.isPlaying ? "Pause" : "Play",
        systemImage: player.isPlaying ? "pause.fill" : "play.fill",
        action: player.togglePlaying
      )
      .labelStyle(.iconOnly)
      .buttonStyle(.plain)
      .frame(width: 16)
      Text("\(minutesAndSeconds(player.currentTime)) / \(minutesAndSeconds(player.length))")
        .monospacedDigit()
      Slider(
        value: Binding(get: { player.currentTime }, set: player.seek(to:)), in: 0...player.length
      )
      .controlSize(.small)
      .accessibilityIdentifier("Position")
    }
    .frame(maxWidth: 560)
    .overlayBadge()
    .padding(.horizontal, 24)
  }
}

/// The given number of seconds as minutes and seconds, such as "1:05".
func minutesAndSeconds(_ seconds: TimeInterval) -> String {
  Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
}
