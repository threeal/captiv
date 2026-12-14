import Testing

@testable import CaptivKit

/// Makes a selection of the given inputs that counts how often it reports a change.
private func makeSelection(_ inputs: FakeCaptureInputs) -> (InputSelection, () -> Int) {
  let selection = InputSelection(provider: inputs)
  var changes = 0
  selection.onChange = { changes += 1 }
  return (selection, { changes })
}

@Test func refreshSelectsDefaultInputWithoutReportingIt() {
  let (selection, changes) = makeSelection(
    FakeCaptureInputs(list: [microphone, card], defaultID: "card"))
  selection.refresh()
  #expect(selection.inputs == [microphone, card])
  #expect(selection.selectedID == "card")
  #expect(changes() == 0)
}

@Test func refreshSelectsFirstInputWhenDefaultIsNotListed() {
  let (selection, _) = makeSelection(
    FakeCaptureInputs(list: [microphone, card], defaultID: "other"))
  selection.refresh()
  #expect(selection.selectedID == "mic")
}

@Test func refreshSelectsNothingWithoutInputs() {
  let (selection, _) = makeSelection(FakeCaptureInputs(list: [], defaultID: nil))
  selection.refresh()
  #expect(selection.inputs.isEmpty)
  #expect(selection.selectedID == nil)
}

@Test func selectReportsTheChange() {
  let (selection, changes) = makeSelection(
    FakeCaptureInputs(list: [microphone, card], defaultID: "mic"))
  selection.refresh()
  selection.select("card")
  #expect(selection.selectedID == "card")
  #expect(changes() == 1)
}

@Test func watchKeepsSelectedInputWhileListed() async {
  let inputs = FakeCaptureInputs(list: [microphone], defaultID: "mic")
  let (selection, changes) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [microphone, card], defaultID: "card")
  await selection.watch()
  #expect(selection.inputs == [microphone, card])
  #expect(selection.selectedID == "mic")
  #expect(selection.availableID == "mic")
  #expect(changes() == 1)
}

@Test func watchKeepsSelectedInputWhenItDisconnects() async {
  let inputs = FakeCaptureInputs(list: [microphone, card], defaultID: "card")
  let (selection, changes) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [microphone], defaultID: "mic")
  await selection.watch()
  #expect(selection.selectedID == "card")
  #expect(selection.availableID == nil)
  #expect(selection.missingInput == card)
  #expect(selection.pickableInputs == [microphone, card])
  #expect(changes() == 1)
}

@Test func watchMakesSelectedInputAvailableWhenItReconnects() async {
  let inputs = FakeCaptureInputs(list: [microphone, card], defaultID: "card")
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [microphone], defaultID: "mic")
  await selection.watch()
  inputs.change(to: [microphone, card], defaultID: "card")
  await selection.watch()
  #expect(selection.availableID == "card")
  #expect(selection.missingInput == nil)
  #expect(selection.pickableInputs == [microphone, card])
}

@Test func selectingAnotherInputStopsWaitingForDisconnectedOne() async {
  let inputs = FakeCaptureInputs(list: [microphone, card], defaultID: "card")
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [microphone], defaultID: "mic")
  await selection.watch()
  selection.select("mic")
  #expect(selection.availableID == "mic")
  #expect(selection.missingInput == nil)
}

@Test func watchKeepsSelectedInputWhenNoInputsAreLeft() async {
  let inputs = FakeCaptureInputs(list: [card], defaultID: "card")
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [], defaultID: nil)
  await selection.watch()
  #expect(selection.inputs.isEmpty)
  #expect(selection.selectedID == "card")
  #expect(selection.missingInput == card)
}

@Test func selectingNoneReportsTheChange() {
  let (selection, changes) = makeSelection(FakeCaptureInputs(list: [card], defaultID: "card"))
  selection.refresh()
  selection.select(nil)
  #expect(selection.selectedID == nil)
  #expect(changes() == 1)
}

@Test func watchKeepsNoneWhenInputsChange() async {
  let inputs = FakeCaptureInputs(list: [microphone], defaultID: "mic")
  let (selection, changes) = makeSelection(inputs)
  selection.refresh()
  selection.select(nil)
  inputs.change(to: [microphone, card], defaultID: "card")
  await selection.watch()
  #expect(selection.selectedID == nil)
  #expect(changes() == 2)
}

@Test func watchKeepsInputChosenAfterNone() async {
  let inputs = FakeCaptureInputs(list: [microphone, card], defaultID: "mic")
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  selection.select(nil)
  selection.select("card")
  inputs.change(to: [card], defaultID: "card")
  await selection.watch()
  #expect(selection.selectedID == "card")
}

@Test func refreshSelectsDefaultInputAfterNone() {
  let (selection, _) = makeSelection(FakeCaptureInputs(list: [card], defaultID: "card"))
  selection.refresh()
  selection.select(nil)
  selection.refresh()
  #expect(selection.selectedID == "card")
}

@Test func watchKeepsInputChosenAfterNoneWhenItDisconnects() async {
  let inputs = FakeCaptureInputs(list: [microphone, card], defaultID: "mic")
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  selection.select(nil)
  selection.select("card")
  inputs.change(to: [microphone], defaultID: "mic")
  await selection.watch()
  #expect(selection.selectedID == "card")
  #expect(selection.availableID == nil)
}

@Test func watchSelectsDefaultInputWhenFirstOneConnects() async {
  let inputs = FakeCaptureInputs(list: [], defaultID: nil)
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [card], defaultID: "card")
  await selection.watch()
  #expect(selection.selectedID == "card")
}

@Test func pickerNameNotesDisconnectedInput() async {
  let inputs = FakeCaptureInputs(list: [card, microphone], defaultID: "card")
  let selection = InputSelection(provider: inputs)
  selection.refresh()
  #expect(selection.pickerName(of: card) == "Capture Card")
  inputs.change(to: [microphone], defaultID: "mic")
  await selection.watch()
  #expect(selection.pickerName(of: card) == "Capture Card (disconnected)")
  #expect(selection.pickerName(of: microphone) == "MacBook Air Microphone")
}

@Test func refreshRestoringNoInputSelectsNone() {
  let (selection, changes) = makeSelection(
    FakeCaptureInputs(list: [microphone, card], defaultID: "mic"))
  selection.refresh(restoring: .noInput)
  #expect(selection.selectedID == nil)
  #expect(selection.setting == .noInput)
  #expect(changes() == 0)
}

@Test func refreshRestoringListedInputSelectsItAsListed() {
  let (selection, _) = makeSelection(
    FakeCaptureInputs(list: [microphone, card], defaultID: "mic"))
  selection.refresh(restoring: .input(CaptureInput(id: "card", name: "Old Card")))
  #expect(selection.availableID == "card")
  #expect(selection.setting == .input(card))
}

@Test func refreshRestoringMissingInputKeepsItSelectedAsDisconnected() {
  let (selection, _) = makeSelection(FakeCaptureInputs(list: [microphone], defaultID: "mic"))
  selection.refresh(restoring: .input(card))
  #expect(selection.selectedID == "card")
  #expect(selection.missingInput == card)
  #expect(selection.pickerName(of: card) == "Capture Card (disconnected)")
  #expect(selection.setting == .input(card))
}

@Test func settingIsOnlyWhatWasChosen() {
  let (selection, _) = makeSelection(
    FakeCaptureInputs(list: [microphone, card], defaultID: "mic"))
  selection.refresh()
  #expect(selection.setting == nil)
  selection.select("card")
  #expect(selection.setting == .input(card))
  selection.select(nil)
  #expect(selection.setting == .noInput)
}
