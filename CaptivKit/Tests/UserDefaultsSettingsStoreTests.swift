import Foundation
import Testing

@testable import CaptivKit

/// User defaults of their own, empty at first, so tests don't share them or touch the real ones.
private func makeDefaults() -> UserDefaults {
  let name = "captiv-tests-\(UUID().uuidString)"
  let defaults = UserDefaults(suiteName: name)!
  defaults.removePersistentDomain(forName: name)
  return defaults
}

/// Saves the given JSON as the settings, as an earlier or later version of Captiv might have.
private func makeDefaults(json: String) -> UserDefaults {
  let defaults = makeDefaults()
  defaults.set(Data(json.utf8), forKey: UserDefaultsSettingsStore.key)
  return defaults
}

@Test func userDefaultsSettingsStoreLoadsEmptySettingsWhenNoneWereSaved() {
  #expect(UserDefaultsSettingsStore(defaults: makeDefaults()).load() == CaptureSettings())
}

@Test func userDefaultsSettingsStoreLoadsWhatItSaved() {
  let settings = CaptureSettings(
    audioInput: .noInput,
    videoInput: .input(card),
    cameraInput: .input(camera),
    cameraPlacement: CameraPlacement(x: 0, y: 0.5, width: 0.4),
    mirrorsCamera: false,
    microphoneInput: .input(microphone),
    audioModes: ["mic": AudioModeSetting(mono)],
    videoModes: ["card": VideoModeSetting(fast)],
    cameraModes: ["cam": VideoModeSetting(small)],
    microphoneModes: ["mic": AudioModeSetting(stereo)],
    recordingQuality: 40
  )
  let defaults = makeDefaults()
  UserDefaultsSettingsStore(defaults: defaults).save(settings)
  #expect(UserDefaultsSettingsStore(defaults: defaults).load() == settings)
}

@Test func userDefaultsSettingsStoreSavesVersionOneLayout() throws {
  let defaults = makeDefaults()
  UserDefaultsSettingsStore(defaults: defaults).save(
    CaptureSettings(
      audioInput: .noInput, videoInput: .input(card), cameraInput: .input(camera),
      cameraPlacement: CameraPlacement(x: 0, y: 0.5, width: 0.4), recordingQuality: 40))
  let data = try #require(defaults.data(forKey: UserDefaultsSettingsStore.key))
  let object = try #require(try JSONSerialization.jsonObject(with: data) as? NSDictionary)
  #expect(
    object
      == [
        "version": 1,
        "audioInput": [:],
        "videoInput": ["id": "card", "name": "Capture Card"],
        "cameraInput": ["id": "cam", "name": "FaceTime HD Camera"],
        "cameraPlacement": ["x": 0, "y": 0.5, "width": 0.4],
        "audioModes": [:],
        "videoModes": [:],
        "cameraModes": [:],
        "microphoneModes": [:],
        "recordingQuality": 40,
      ] as NSDictionary
  )
}

@Test func userDefaultsSettingsStoreLoadsEmptySettingsFromUnknownVersion() {
  let defaults = makeDefaults(json: #"{"version": 2, "recordingQuality": 40}"#)
  #expect(UserDefaultsSettingsStore(defaults: defaults).load() == CaptureSettings())
}

@Test func userDefaultsSettingsStoreLoadsEmptySettingsFromUnreadableData() {
  let defaults = makeDefaults(json: "not json")
  #expect(UserDefaultsSettingsStore(defaults: defaults).load() == CaptureSettings())
}

@Test func userDefaultsSettingsStoreKeepsValuesReadableWithoutOthers() {
  let defaults = makeDefaults(
    json:
      #"{"version": 1, "audioInput": {"id": "mic"}, "videoModes": [], "recordingQuality": "high"}"#
  )
  #expect(
    UserDefaultsSettingsStore(defaults: defaults).load()
      == CaptureSettings(audioInput: .input(CaptureInput(id: "mic", name: "mic")))
  )
}
