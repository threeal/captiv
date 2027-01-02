/// What holding the recording player's position slider does: keeps the controls showing, and holds playing still at
/// each position the slider moves to, until it's released.
final class PositionSliderHold {
  private let controls: ControlsVisibility
  private let player: RecordingPlayer

  init(controls: ControlsVisibility, player: RecordingPlayer) {
    self.controls = controls
    self.player = player
  }

  /// Holds the controls and the player while the given value says the slider is held, and lets go of both once it's
  /// released.
  func hold(_ isHeld: Bool) {
    controls.hold(isHeld)
    player.scrub(isHeld)
  }
}
