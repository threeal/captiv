import Testing

@testable import CaptivKit

private final class FakeAudioInputs: AudioInputProvider {
  var list: [AudioInput]
  var defaultID: String?
  private let stream: AsyncStream<Void>
  private let continuation: AsyncStream<Void>.Continuation

  init(list: [AudioInput], defaultID: String?) {
    self.list = list
    self.defaultID = defaultID
    (stream, continuation) = AsyncStream.makeStream()
  }

  func inputs() -> [AudioInput] {
    list
  }

  func defaultInputID() -> String? {
    defaultID
  }

  func changes() -> AsyncStream<Void> {
    stream
  }

  /// Changes the listed inputs and reports the change once, then ends the stream so watching returns.
  func change(to list: [AudioInput], defaultID: String?) {
    self.list = list
    self.defaultID = defaultID
    continuation.yield()
    continuation.finish()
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

private final class QueuedAudioLevels: AudioLevelSource {
  private var queue: [Float?]

  init(_ queue: [Float?]) {
    self.queue = queue
  }

  func level() -> Float? {
    queue.removeFirst()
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
    levels: FixedAudioLevel(decibels: nil),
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
    levels: FixedAudioLevel(decibels: nil),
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
    levels: FixedAudioLevel(decibels: nil),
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
    levels: FixedAudioLevel(decibels: nil),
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
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  audio.select(nil)
  #expect(playback.played == ["mic", nil])
  #expect(sleepBlocker.blocking == [true, false])
}

@Test func levelsStartSilent() {
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [], defaultID: nil),
    playback: RecordingAudioPlayback(),
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: RecordingSleepBlocker()
  )
  #expect(audio.levels == Array(repeating: 0, count: AudioModel.levelCount))
}

@Test func sampleLevelScalesDecibelsBetweenSilenceAndFullScale() {
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [], defaultID: nil),
    playback: RecordingAudioPlayback(),
    levels: QueuedAudioLevels([0, -25, -50, -80, 3, nil]),
    sleepBlocker: RecordingSleepBlocker()
  )
  for _ in 0..<6 {
    audio.sampleLevel()
  }
  #expect(audio.levels.count == AudioModel.levelCount)
  #expect(audio.levels.suffix(6) == [1, 0.5, 0, 0, 1, 0])
}

@Test func sampleLevelDropsOldestLevel() {
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [], defaultID: nil),
    playback: RecordingAudioPlayback(),
    levels: FixedAudioLevel(decibels: 0),
    sleepBlocker: RecordingSleepBlocker()
  )
  for _ in 0..<AudioModel.levelCount {
    audio.sampleLevel()
  }
  #expect(audio.levels == Array(repeating: 1, count: AudioModel.levelCount))
}

@Test func watchInputsKeepsSelectedInputWhileListed() async {
  let inputs = FakeAudioInputs(list: [microphone], defaultID: "mic")
  let playback = RecordingAudioPlayback()
  let audio = AudioModel(
    inputs: inputs,
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: RecordingSleepBlocker()
  )
  audio.refresh()
  inputs.change(to: [microphone, card], defaultID: "card")
  await audio.watchInputs()
  #expect(audio.inputs == [microphone, card])
  #expect(audio.selectedInputID == "mic")
  #expect(playback.played == ["mic"])
}

@Test func watchInputsPlaysDefaultInputWhenSelectedOneIsRemoved() async {
  let inputs = FakeAudioInputs(list: [microphone, card], defaultID: "card")
  let playback = RecordingAudioPlayback()
  let audio = AudioModel(
    inputs: inputs,
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: RecordingSleepBlocker()
  )
  audio.refresh()
  inputs.change(to: [microphone], defaultID: "mic")
  await audio.watchInputs()
  #expect(audio.inputs == [microphone])
  #expect(audio.selectedInputID == "mic")
  #expect(playback.played == ["card", "mic"])
}

@Test func watchInputsStopsPlayingWhenNoInputsAreLeft() async {
  let inputs = FakeAudioInputs(list: [card], defaultID: "card")
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: inputs,
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  inputs.change(to: [], defaultID: nil)
  await audio.watchInputs()
  #expect(audio.inputs.isEmpty)
  #expect(audio.selectedInputID == nil)
  #expect(playback.played == ["card", nil])
  #expect(sleepBlocker.blocking == [true, false])
}

@Test func watchInputsPlaysDefaultInputWhenFirstOneConnects() async {
  let inputs = FakeAudioInputs(list: [], defaultID: nil)
  let playback = RecordingAudioPlayback()
  let audio = AudioModel(
    inputs: inputs,
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: RecordingSleepBlocker()
  )
  audio.refresh()
  inputs.change(to: [card], defaultID: "card")
  await audio.watchInputs()
  #expect(audio.selectedInputID == "card")
  #expect(playback.played == [nil, "card"])
}

@Test func startsPlaying() {
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [], defaultID: nil),
    playback: RecordingAudioPlayback(),
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: RecordingSleepBlocker()
  )
  #expect(audio.isPlaying)
}

@Test func stoppingKeepsSelectedInputButStopsPlayingIt() {
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [microphone], defaultID: "mic"),
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  audio.setPlaying(false)
  #expect(!audio.isPlaying)
  #expect(audio.selectedInputID == "mic")
  #expect(playback.played == ["mic", nil])
  #expect(sleepBlocker.blocking == [true, false])
}

@Test func resumingPlaysSelectedInputAgain() {
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [microphone], defaultID: "mic"),
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  audio.setPlaying(false)
  audio.setPlaying(true)
  #expect(audio.isPlaying)
  #expect(playback.played == ["mic", nil, "mic"])
  #expect(sleepBlocker.blocking == [true, false, true])
}

@Test func selectingWhileStoppedDoesNotPlay() {
  let playback = RecordingAudioPlayback()
  let sleepBlocker = RecordingSleepBlocker()
  let audio = AudioModel(
    inputs: FakeAudioInputs(list: [microphone, card], defaultID: "mic"),
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: sleepBlocker
  )
  audio.refresh()
  audio.setPlaying(false)
  audio.select("card")
  #expect(audio.selectedInputID == "card")
  #expect(playback.played == ["mic", nil, nil])
  #expect(sleepBlocker.blocking == [true, false, false])
}

@Test func watchInputsSelectsDefaultInputWithoutPlayingWhileStopped() async {
  let inputs = FakeAudioInputs(list: [microphone, card], defaultID: "card")
  let playback = RecordingAudioPlayback()
  let audio = AudioModel(
    inputs: inputs,
    playback: playback,
    levels: FixedAudioLevel(decibels: nil),
    sleepBlocker: RecordingSleepBlocker()
  )
  audio.refresh()
  audio.setPlaying(false)
  inputs.change(to: [microphone], defaultID: "mic")
  await audio.watchInputs()
  #expect(audio.selectedInputID == "mic")
  #expect(playback.played == ["card", nil, nil])
}
