import Observation

/// The inputs of one kind, audio or video, and which of them is selected.
@Observable
public final class InputSelection {
  public private(set) var inputs: [CaptureInput] = []
  /// The selected input's ID, or nil when none is, either because the user chose none or because there's none to pick.
  public private(set) var selectedID: String?

  /// Called after the selection changes through ``select(_:)`` or ``watch()``, so the owner can update playback.
  @ObservationIgnored var onChange: () -> Void = {}

  /// Whether the user chose no input, which stays chosen while inputs connect and disconnect.
  private var choseNone = false

  private let provider: any CaptureInputProvider

  init(provider: any CaptureInputProvider) {
    self.provider = provider
  }

  /// Lists the inputs again and selects the default one, or the first one when the default isn't listed, without calling ``onChange``.
  func refresh() {
    inputs = provider.inputs()
    choseNone = false
    selectDefault()
  }

  /// Lists the inputs again each time one connects or disconnects, until the calling task is cancelled.
  ///
  /// The selected input stays selected while it's still listed, and so does no input when the user chose none.
  /// Once the selected input is gone, or the first one connects, the default one is selected instead, as in ``refresh()``.
  func watch() async {
    for await _ in provider.changes() {
      inputs = provider.inputs()
      if !choseNone && !inputs.contains(where: { $0.id == selectedID }) {
        selectDefault()
        onChange()
      }
    }
  }

  /// Selects the input with the given ID, or none when it's nil.
  public func select(_ inputID: String?) {
    selectedID = inputID
    choseNone = inputID == nil
    onChange()
  }

  private func selectDefault() {
    let defaultID = provider.defaultInputID()
    selectedID = inputs.contains { $0.id == defaultID } ? defaultID : inputs.first?.id
  }
}
