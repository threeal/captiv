import AVFoundation
import AppKit
import CaptivKit

/// Plays a recording's movies from the Movies folder, each through a player of its own, both started at the same moment
/// on the host clock so they stay in step.
///
/// The players play as soon as asked rather than waiting to buffer, since a delay in one would put it behind the other.
/// Each movie's sound is measured as it plays, whatever the volume it's played at.
public final class MoviesRecordingPlayback: RecordingPlayback {
  private let consolePlayer = AVPlayer()
  private let playerPlayer = AVPlayer()
  private let consoleView: PlayerLayerView
  private let playerView: PlayerLayerView
  private let consoleMeter = MovieLevelMeter()
  private let playerMeter = MovieLevelMeter()

  public init() {
    consolePlayer.automaticallyWaitsToMinimizeStalling = false
    playerPlayer.automaticallyWaitsToMinimizeStalling = false
    consoleView = PlayerLayerView(player: consolePlayer, gravity: .resizeAspect)
    playerView = PlayerLayerView(player: playerPlayer, gravity: .resizeAspectFill)
  }

  public var consolePreview: any VideoPreview {
    FixedViewPreview(view: consoleView)
  }

  public var playerPreview: any VideoPreview {
    FixedViewPreview(view: playerView)
  }

  public var consoleLevel: any AudioLevelSource {
    consoleMeter
  }

  public var playerLevel: any AudioLevelSource {
    playerMeter
  }

  public func load(console: String?, player: String?) async -> LoadedMovies {
    LoadedMovies(
      console: await load(console, into: consolePlayer, measuredBy: consoleMeter),
      player: await load(player, into: playerPlayer, measuredBy: playerMeter))
  }

  public func mirrorPlayer(_ mirrored: Bool) {
    playerView.isMirrored = mirrored
  }

  public func pause(at times: MovieTimes) {
    pause(consolePlayer, at: times.console)
    pause(playerPlayer, at: times.player)
  }

  public func play(from times: MovieTimes, at start: Date) {
    let hostStart = CMTimeAdd(
      CMClockGetTime(CMClockGetHostTimeClock()), Self.time(start.timeIntervalSinceNow))
    play(consolePlayer, from: times.console, at: hostStart)
    play(playerPlayer, from: times.player, at: hostStart)
  }

  public func stop() {
    for player in [consolePlayer, playerPlayer] {
      player.pause()
      player.replaceCurrentItem(with: nil)
    }
  }

  /// Loads the movie at the given path among the recordings into the given player, its sound measured by the given
  /// meter, or empties the player when there's no path or the movie can't be read.
  private func load(_ path: String?, into player: AVPlayer, measuredBy meter: MovieLevelMeter)
    async -> LoadedMovie?
  {
    player.replaceCurrentItem(with: nil)
    meter.reset()
    guard let path else { return nil }
    let asset = AVURLAsset(url: userFileURL(in: "Movies", named: path))
    guard let duration = try? await asset.load(.duration) else { return nil }
    var aspectRatio: Double?
    if let track = try? await asset.loadTracks(withMediaType: .video).first,
      let (size, transform) = try? await track.load(.naturalSize, .preferredTransform)
    {
      let frame = CGRect(origin: .zero, size: size).applying(transform)
      aspectRatio = frame.height > 0 ? abs(frame.width / frame.height) : nil
    }
    let item = AVPlayerItem(asset: asset)
    let soundTrack = try? await asset.loadTracks(withMediaType: .audio).first
    if let soundTrack {
      item.audioMix = meter.audioMix(measuring: soundTrack)
    }
    player.replaceCurrentItem(with: item)
    return LoadedMovie(
      duration: duration.seconds, aspectRatio: aspectRatio, hasSound: soundTrack != nil)
  }

  private func pause(_ player: AVPlayer, at time: TimeInterval?) {
    player.pause()
    guard let time else { return }
    player.seek(to: Self.time(max(time, 0)), toleranceBefore: .zero, toleranceAfter: .zero)
  }

  /// Plays the given player from the given time at the given host time, or from its beginning that much later for a
  /// negative time.
  private func play(_ player: AVPlayer, from time: TimeInterval?, at hostStart: CMTime) {
    guard let time, player.currentItem != nil else { return }
    if time >= 0 {
      player.setRate(1, time: Self.time(time), atHostTime: hostStart)
    } else {
      player.setRate(1, time: .zero, atHostTime: CMTimeAdd(hostStart, Self.time(-time)))
    }
  }

  private static func time(_ seconds: TimeInterval) -> CMTime {
    CMTime(seconds: seconds, preferredTimescale: 1_000_000_000)
  }
}

/// Makes the same view each time.
private struct FixedViewPreview: VideoPreview {
  let view: NSView

  func makeView() -> NSView {
    view
  }
}

/// A view whose layer shows a player's video, scaled to the view by the given gravity, and mirrored when asked.
private final class PlayerLayerView: NSView {
  private let playerLayer: AVPlayerLayer

  var isMirrored = false {
    didSet { needsLayout = true }
  }

  init(player: AVPlayer, gravity: AVLayerVideoGravity) {
    playerLayer = AVPlayerLayer(player: player)
    super.init(frame: .zero)
    playerLayer.videoGravity = gravity
    wantsLayer = true
    layer?.addSublayer(playerLayer)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) isn't supported")
  }

  override func layout() {
    super.layout()
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    playerLayer.setAffineTransform(
      isMirrored ? CGAffineTransform(scaleX: -1, y: 1) : .identity)
    playerLayer.frame = bounds
    CATransaction.commit()
  }
}
