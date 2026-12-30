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

/// Saves the given JSON as the playback preferences, as an earlier or later version of Captiv might have.
private func makeDefaults(json: String) -> UserDefaults {
  let defaults = makeDefaults()
  defaults.set(Data(json.utf8), forKey: UserDefaultsPlaybackPreferences.key)
  return defaults
}

@Test func userDefaultsPlaybackPreferencesShiftNothingWhenNoneWereSaved() {
  #expect(UserDefaultsPlaybackPreferences(defaults: makeDefaults()).playerShift(of: "a") == 0)
}

@Test func userDefaultsPlaybackPreferencesKeepEachRecordingsShift() throws {
  let defaults = makeDefaults()
  let preferences = UserDefaultsPlaybackPreferences(defaults: defaults)
  preferences.setPlayerShift(-0.12, of: "a")
  preferences.setPlayerShift(0.03, of: "b")
  preferences.setPlayerShift(0, of: "b")
  let reloaded = UserDefaultsPlaybackPreferences(defaults: defaults)
  #expect(reloaded.playerShift(of: "a") == -0.12)
  #expect(reloaded.playerShift(of: "b") == 0)
  let saved = try JSONSerialization.jsonObject(
    with: try #require(defaults.data(forKey: UserDefaultsPlaybackPreferences.key)))
  #expect((saved as? [String: Any])?["version"] as? Int == 1)
  #expect(((saved as? [String: Any])?["recordings"] as? [String: Any])?.keys.sorted() == ["a"])
}

@Test func userDefaultsPlaybackPreferencesReadVersion1() {
  let preferences = UserDefaultsPlaybackPreferences(
    defaults: makeDefaults(
      json:
        #"{"version": 1, "recordings": {"a": {"playerShift": -0.2}, "b": {"playerShift": "x"}}}"#))
  #expect(preferences.playerShift(of: "a") == -0.2)
  #expect(preferences.playerShift(of: "b") == 0)
}

@Test func userDefaultsPlaybackPreferencesShiftNothingFromUnreadablePreferences() {
  for json in [
    #"{"version": 2, "recordings": {"a": {"playerShift": -0.2}}}"#,
    #"{"version": 1, "recordings": []}"#,
    "not JSON",
  ] {
    #expect(
      UserDefaultsPlaybackPreferences(defaults: makeDefaults(json: json)).playerShift(of: "a") == 0)
  }
}

@Test func inMemoryPlaybackPreferencesKeepEachRecordingsShift() {
  let preferences = InMemoryPlaybackPreferences()
  #expect(preferences.playerShift(of: "a") == 0)
  preferences.setPlayerShift(0.05, of: "a")
  #expect(preferences.playerShift(of: "a") == 0.05)
  #expect(preferences.playerShift(of: "b") == 0)
}

@Test func millisecondsAreWholeAndSignedUnlessZero() {
  #expect(milliseconds(-0.12) == "-120 ms")
  #expect(milliseconds(0.0304) == "+30 ms")
  #expect(milliseconds(0) == "0 ms")
}
