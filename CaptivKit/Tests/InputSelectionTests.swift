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
  #expect(changes() == 0)
}

@Test func watchSelectsDefaultInputWhenSelectedOneIsRemoved() async {
  let inputs = FakeCaptureInputs(list: [microphone, card], defaultID: "card")
  let (selection, changes) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [microphone], defaultID: "mic")
  await selection.watch()
  #expect(selection.selectedID == "mic")
  #expect(changes() == 1)
}

@Test func watchSelectsNothingWhenNoInputsAreLeft() async {
  let inputs = FakeCaptureInputs(list: [card], defaultID: "card")
  let (selection, changes) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [], defaultID: nil)
  await selection.watch()
  #expect(selection.inputs.isEmpty)
  #expect(selection.selectedID == nil)
  #expect(changes() == 1)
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
  #expect(changes() == 1)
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

@Test func watchSelectsDefaultInputWhenSelectedOneIsRemovedAfterNone() async {
  let inputs = FakeCaptureInputs(list: [microphone, card], defaultID: "mic")
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  selection.select(nil)
  selection.select("card")
  inputs.change(to: [microphone], defaultID: "mic")
  await selection.watch()
  #expect(selection.selectedID == "mic")
}

@Test func watchSelectsDefaultInputWhenFirstOneConnects() async {
  let inputs = FakeCaptureInputs(list: [], defaultID: nil)
  let (selection, _) = makeSelection(inputs)
  selection.refresh()
  inputs.change(to: [card], defaultID: "card")
  await selection.watch()
  #expect(selection.selectedID == "card")
}
