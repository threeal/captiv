import CoreGraphics
import Foundation

@testable import CaptivKit

final class FakeCaptureInputs: CaptureInputProvider {
  var list: [CaptureInput]
  var defaultID: String?
  private var stream: AsyncStream<Void>
  private var continuation: AsyncStream<Void>.Continuation
  private var isFinished = false

  init(list: [CaptureInput], defaultID: String?) {
    self.list = list
    self.defaultID = defaultID
    (stream, continuation) = AsyncStream.makeStream()
  }

  func inputs() -> [CaptureInput] {
    list
  }

  func defaultInputID() -> String? {
    defaultID
  }

  func changes() -> AsyncStream<Void> {
    stream
  }

  /// Changes the listed inputs and reports the change once, then ends the stream so watching returns.
  /// A later change starts a new stream, so watching again sees it.
  func change(to list: [CaptureInput], defaultID: String?) {
    renewIfFinished()
    self.list = list
    self.defaultID = defaultID
    continuation.yield()
    finish()
  }

  /// Ends the stream without any change, so watching returns.
  func finish() {
    renewIfFinished()
    continuation.finish()
    isFinished = true
  }

  private func renewIfFinished() {
    if isFinished {
      (stream, continuation) = AsyncStream.makeStream()
      isFinished = false
    }
  }
}

struct Played: Equatable {
  var audio: String?
  var video: String?
  var mode: String? = nil
  var audioMode: String? = nil
}

final class RecordingCapturePlayback: CapturePlayback {
  private(set) var played: [Played] = []

  func play(
    audioInputID: String?, audioModeID: String?, videoInputID: String?, videoModeID: String?
  ) {
    played.append(
      Played(audio: audioInputID, video: videoInputID, mode: videoModeID, audioMode: audioModeID))
  }
}

struct Shown: Equatable {
  var camera: String?
  var mode: String? = nil
  var microphone: String? = nil
  var microphoneMode: String? = nil
}

final class RecordingPlayerPlayback: PlayerPlayback {
  private(set) var shown: [Shown] = []
  private(set) var mirrored: [Bool] = []

  func mirrorPreview(_ mirrored: Bool) {
    self.mirrored.append(mirrored)
  }

  func play(
    cameraInputID: String?, cameraModeID: String?, microphoneInputID: String?,
    microphoneModeID: String?
  ) {
    shown.append(
      Shown(
        camera: cameraInputID, mode: cameraModeID, microphone: microphoneInputID,
        microphoneMode: microphoneModeID))
  }
}

/// Records which calls it got and the path and quality each recording started with, and reports the given size, or
/// nil to act as if the recording ended on its own, and the given start.
final class FakeRecorder: CaptureRecorder {
  private(set) var calls: [String] = []
  private(set) var paths: [String] = []
  private(set) var qualities: [Double] = []
  var bytes: Int64? = 0
  var start: Date?

  func startRecording(at path: String, quality: Double) {
    calls.append("start")
    paths.append(path)
    qualities.append(quality)
  }

  func stopRecording() {
    calls.append("stop")
  }

  func recordedBytes() -> Int64? {
    bytes
  }

  func recordingStart() -> Date? {
    start
  }
}

/// Keeps each recording's info it was asked to save, along with its folder.
final class MemoryRecordingInfoSaver: RecordingInfoSaver {
  private(set) var saved: [(info: RecordingInfo, folder: String)] = []

  func save(_ info: RecordingInfo, inFolder path: String) {
    saved.append((info, path))
  }
}

/// Counts the screenshots it was asked to save, reporting each as saved or not as told.
final class FakeScreenshotSaver: ScreenshotSaver {
  private(set) var saves = 0
  var succeeds = true

  func saveScreenshot() async -> Bool {
    saves += 1
    return succeeds
  }
}

/// Lists the given modes for each input ID, with the given active mode, and none for any other input.
final class FakeVideoModes: VideoModeProvider {
  var modes: [String: [VideoMode]]
  var active: [String: String]

  init(modes: [String: [VideoMode]] = [:], active: [String: String] = [:]) {
    self.modes = modes
    self.active = active
  }

  func modes(ofInputID inputID: String) -> [VideoMode] {
    modes[inputID] ?? []
  }

  func activeModeID(ofInputID inputID: String) -> String? {
    active[inputID]
  }
}

/// Lists the given audio modes for each input ID, with the given active mode, and none for any other input.
final class FakeAudioModes: AudioModeProvider {
  var modes: [String: [AudioMode]]
  var active: [String: String]

  init(modes: [String: [AudioMode]] = [:], active: [String: String] = [:]) {
    self.modes = modes
    self.active = active
  }

  func modes(ofInputID inputID: String) -> [AudioMode] {
    modes[inputID] ?? []
  }

  func activeModeID(ofInputID inputID: String) -> String? {
    active[inputID]
  }
}

final class RecordingSleepBlocker: SleepBlocker {
  private(set) var blocking: [Bool] = []

  func setBlocking(_ blocking: Bool) {
    self.blocking.append(blocking)
  }
}

final class QueuedAudioLevels: AudioLevelSource {
  private var queue: [Float?]

  init(_ queue: [Float?]) {
    self.queue = queue
  }

  func level() -> Float? {
    queue.removeFirst()
  }
}

final class FakeCaptureAccess: CaptureAccess {
  var allowed: Bool

  /// What's known without asking.
  private let current: Bool?

  /// How many times access was asked for.
  private(set) var requests = 0

  /// Access that was already answered before launch, so it's known without asking.
  convenience init(allowed: Bool) {
    self.init(allowed: allowed, current: allowed)
  }

  init(allowed: Bool, current: Bool?) {
    self.allowed = allowed
    self.current = current
  }

  func currentAccess() -> Bool? {
    current
  }

  func requestAccess() async -> Bool {
    requests += 1
    return allowed
  }
}

/// Starts with the given settings and keeps the last ones saved.
final class MemorySettingsStore: SettingsStore {
  private(set) var saved: CaptureSettings

  init(_ settings: CaptureSettings = CaptureSettings()) {
    saved = settings
  }

  func load() -> CaptureSettings {
    saved
  }

  func save(_ settings: CaptureSettings) {
    saved = settings
  }
}

let card = CaptureInput(id: "card", name: "Capture Card")
let microphone = CaptureInput(id: "mic", name: "MacBook Air Microphone")
let camera = CaptureInput(id: "cam", name: "FaceTime HD Camera")

let fast = VideoMode(id: "fast", encoding: "YUV 4:2:0", width: 1920, height: 1080, frameRate: 60)
let slow = VideoMode(id: "slow", encoding: "YUV 4:2:0", width: 1920, height: 1080, frameRate: 15)
let small = VideoMode(id: "small", encoding: "MJPEG", width: 1280, height: 720, frameRate: 60)
let vga = VideoMode(id: "vga", encoding: "YUV 4:2:0", width: 640, height: 480, frameRate: 30)

let stereo = AudioMode(id: "stereo", sampleRate: 48000, channelCount: 2, bitDepth: 16)
let mono = AudioMode(id: "mono", sampleRate: 44100, channelCount: 1, bitDepth: 32)

/// Lists the given folders, deleting from them as asked, and records what it was asked to open and show.
final class FakeRecordingStore: RecordingStore {
  var list: [RecordingFolder]
  /// How long each movie plays, by its path, leaving one that can't be read out.
  var durations: [String: TimeInterval] = [:]
  /// The paths of the movies without a picture.
  var soundOnly: Set<String> = []
  /// How many bytes each file takes, by its path, leaving one whose size can't be read out.
  var sizes: [String: Int64] = [:]
  /// The paths of the movies without sound.
  var silent: Set<String> = []
  private(set) var deleted: [String] = []
  private(set) var frameLoads: [(path: String, time: TimeInterval, maxPixelSize: Int)] = []

  init(_ list: [RecordingFolder] = []) {
    self.list = list
  }

  func folders() -> [RecordingFolder] {
    list
  }

  func delete(folder name: String) {
    deleted.append(name)
    list.removeAll { $0.name == name }
  }

  func duration(ofMovieAt path: String) async -> TimeInterval? {
    durations[path]
  }

  func size(ofFileAt path: String) async -> Int64? {
    sizes[path]
  }

  func hasSound(movieAt path: String) async -> Bool {
    durations[path] != nil && !silent.contains(path)
  }

  /// A 1-pixel picture, unless the movie can't be read or has no picture.
  func frame(ofMovieAt path: String, at time: TimeInterval, maxPixelSize: Int) async -> CGImage? {
    frameLoads.append((path, time, maxPixelSize))
    guard durations[path] != nil, !soundOnly.contains(path) else { return nil }
    return CGContext(
      data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )?.makeImage()
  }
}

/// Lists the files with the given names, deleting from them as asked, with a 1-pixel picture for each, counting the thumbnails it was
/// asked to load and at which size.
final class FakeScreenshotStore: ScreenshotStore {
  var list: [String]
  private(set) var thumbnailLoads: [(name: String, maxPixelSize: Int)] = []
  private(set) var deleted: [String] = []

  init(_ list: [String] = []) {
    self.list = list
  }

  func fileNames() -> [String] {
    list
  }

  func thumbnail(of name: String, maxPixelSize: Int) async -> CGImage? {
    thumbnailLoads.append((name, maxPixelSize))
    return Self.picture()
  }

  func image(of name: String) async -> CGImage? {
    Self.picture()
  }

  func delete(_ name: String) {
    deleted.append(name)
    list.removeAll { $0 == name }
  }

  private static func picture() -> CGImage? {
    CGContext(
      data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )?.makeImage()
  }
}

/// Loads the given movies, whichever paths it's given, recording what it was asked to do.
final class FakeRecordingPlayback: RecordingPlayback {
  var movies: LoadedMovies
  /// How loud each movie's sound is, in dB, or nil for none.
  var consoleDecibels: Float?
  var playerDecibels: Float?
  private(set) var loaded: [(console: String?, player: String?)] = []
  private(set) var mirrored: [Bool] = []
  private(set) var paused: [MovieTimes] = []
  private(set) var played: [(times: MovieTimes, start: Date)] = []
  private(set) var stops = 0

  init(_ movies: LoadedMovies = LoadedMovies()) {
    self.movies = movies
  }

  var consolePreview: any VideoPreview {
    BlankVideoPreview()
  }

  var playerPreview: any VideoPreview {
    BlankVideoPreview()
  }

  var consoleLevel: any AudioLevelSource {
    FixedAudioLevel(decibels: consoleDecibels)
  }

  var playerLevel: any AudioLevelSource {
    FixedAudioLevel(decibels: playerDecibels)
  }

  func load(console: String?, player: String?) async -> LoadedMovies {
    loaded.append((console, player))
    return movies
  }

  func mirrorPlayer(_ mirrored: Bool) {
    self.mirrored.append(mirrored)
  }

  func pause(at times: MovieTimes) {
    paused.append(times)
  }

  func play(from times: MovieTimes, at start: Date) {
    played.append((times, start))
  }

  func stop() {
    stops += 1
  }
}

/// A clock standing still until moved on.
final class FakeClock {
  var date = Date(timeIntervalSince1970: 1_000)

  func now() -> Date {
    date
  }

  func advance(by seconds: TimeInterval) {
    date = date.addingTimeInterval(seconds)
  }
}
