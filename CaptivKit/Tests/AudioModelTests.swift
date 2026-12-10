import Testing

@testable import CaptivKit

private struct FakeAudioInputs: AudioInputProvider {
  var list: [AudioInput]
  var defaultID: String?

  func inputs() -> [AudioInput] {
    list
  }

  func defaultInputID() -> String? {
    defaultID
  }
}

private final class RecordingAudioPlayback: AudioPlayback {
  private(set) var played: [String?] = []

  func play(inputID: String?) {
    played.append(inputID)
  }
}

private final class RecordingSleepBlocker: SleepBlocker {
  private(set) var blocking: [Bool] = []

  func setBlocking(_ blocking: Bool) {
    self.blocking.append(blocking)
  }
}

private let card = AudioInput(id: "card", name: "Capture Card")
private let microphone = AudioInput(id: "mic", name: "MacBook Air Microphone")

@Test func refreshPlaysDefaultInput() {
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [microphone, card], defaultID: "card"),
    playback: playback,
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  #expect(audio.inputs == [microphone, card])
  #expect(audio.selectedInputID == "card")
  #expect(playback.played == ["card"])
  #expect(sleepBlocker.blocking == [true])
}

@Test func refreshPlaysFirstInputWhenDefaultIsNotListed() {
  let playback = RecordingAudioPlayback()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [microphone, card], defaultID: "other"),
    playback: playback,
    sleepBlocker: RecordingSleepBlocker()
  )
  audio.refresh()
  #expect(audio.selectedInputID == "mic")
  #expect(playback.played == ["mic"])
}

@Test func refreshStopsPlayingWithoutInputs() {
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [], defaultID: nil),
    playback: playback,
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  #expect(audio.inputs.isEmpty)
  #expect(audio.selectedInputID == nil)
  #expect(playback.played == [nil])
  #expect(sleepBlocker.blocking == [false])
}

@Test func selectPlaysSelectedInput() {
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [microphone, card], defaultID: "mic"),
    playback: playback,
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  audio.select("card")
  #expect(audio.selectedInputID == "card")
  #expect(playback.played == ["mic", "card"])
  #expect(sleepBlocker.blocking == [true, true])
}

@Test func selectingNoInputLetsTheMacSleep() {
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [microphone], defaultID: "mic"),
    playback: playback,
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  audio.select(nil)
  #expect(playback.played == ["mic", nil])
  #expect(sleepBlocker.blocking == [true, false])
}
