import Testing

@testable import CaptivKit

@Test func listsNamedInputs() {
  let inputs = StaticAudioInputs(list: "Capture Card,MacBook Air Microphone")
  #expect(
    inputs.inputs() == [
      AudioInput(id: "Capture Card", name: "Capture Card"),
      AudioInput(id: "MacBook Air Microphone", name: "MacBook Air Microphone"),
    ]
  )
  #expect(inputs.defaultInputID() == nil)
}

@Test func reportsNoChanges() async {
  var changes = StaticAudioInputs(list: "Capture Card").changes().makeAsyncIterator()
  #expect(await changes.next() == nil)
}

@Test func listsNoInputsFromEmptyList() {
  #expect(StaticAudioInputs(list: "").inputs().isEmpty)
}

@Test func silentPlaybackAcceptsAnyInput() {
  SilentAudioPlayback().play(inputID: "Capture Card")
}
