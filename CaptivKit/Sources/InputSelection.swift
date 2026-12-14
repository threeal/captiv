import Observation

/// The inputs of one kind, audio or video, and which of them is selected.
@Observable
public final class InputSelection {
  public private(set) var inputs: [CaptureInput] = []

  /// The selected input, which stays selected while it's disconnected, or nil when none is, either because the user
  /// chose none or because there was none to pick.
  private var selectedInput: CaptureInput?

  /// Called after the selection changes through ``select(_:)``, or after the inputs change while ``watch()`` runs,
  /// so the owner can update playback.
  @ObservationIgnored var onChange: () -> Void = {}

  /// Whether the user chose no input, which stays chosen while inputs connect and disconnect.
  private var choseNone = false

  /// Whether the user chose the selected input, rather than it being selected as the default.
  private var choseInput = false

  private let provider: any CaptureInputProvider

  init(provider: any CaptureInputProvider) {
    self.provider = provider
  }

  /// The selected input's ID, whether it's connected or not.
  public var selectedID: String? {
    selectedInput?.id
  }

  /// The selected input's ID while it's connected, or nil while it's disconnected or none is selected.
  public var availableID: String? {
    missingInput == nil ? selectedInput?.id : nil
  }

  /// The selected input while it's disconnected, waiting for it to connect again.
  public var missingInput: CaptureInput? {
    guard let selectedInput, !inputs.contains(where: { $0.id == selectedInput.id }) else {
      return nil
    }
    return selectedInput
  }

  /// The inputs to show in a picker: the listed ones, then the selected one while it's disconnected.
  public var pickableInputs: [CaptureInput] {
    inputs + (missingInput.map { [$0] } ?? [])
  }

  /// The input's name as a picker shows it, noting when it's the selected one waiting to reconnect.
  public func pickerName(of input: CaptureInput) -> String {
    input.id == missingInput?.id ? "\(input.name) (disconnected)" : input.name
  }

  /// What the user set this kind of input to, or nil while nothing was chosen and the default is selected instead.
  var setting: InputSetting? {
    if choseNone {
      return .noInput
    }
    guard choseInput, let selectedInput else { return nil }
    return .input(selectedInput)
  }

  /// Lists the inputs again and selects the one the given setting names, without calling ``onChange``.
  ///
  /// A named input that isn't listed stays selected while disconnected, to play once it connects. Without a setting,
  /// it selects the default input, or the first one when the default isn't listed.
  func refresh(restoring setting: InputSetting? = nil) {
    inputs = provider.inputs()
    switch setting {
    case .noInput:
      selectedInput = nil
      choseNone = true
      choseInput = false
    case .input(let input):
      selectedInput = inputs.first { $0.id == input.id } ?? input
      choseNone = false
      choseInput = true
    case nil:
      choseNone = false
      choseInput = false
      selectDefault()
    }
  }

  /// Lists the inputs again each time one connects or disconnects, until the calling task is cancelled.
  ///
  /// The selected input stays selected when it disconnects, becoming available again once it reconnects, and so does no
  /// input when the user chose none. Only when nothing was selected because there was nothing to pick does the default
  /// one get selected, as in ``refresh()``.
  func watch() async {
    for await _ in provider.changes() {
      inputs = provider.inputs()
      if selectedInput == nil && !choseNone {
        selectDefault()
      }
      onChange()
    }
  }

  /// Selects the input with the given ID, or none when it's nil.
  public func select(_ inputID: String?) {
    if inputID != selectedID {
      selectedInput = inputs.first { $0.id == inputID }
    }
    choseNone = inputID == nil
    choseInput = inputID != nil
    onChange()
  }

  private func selectDefault() {
    let defaultID = provider.defaultInputID()
    selectedInput = inputs.first { $0.id == defaultID } ?? inputs.first
  }
}
