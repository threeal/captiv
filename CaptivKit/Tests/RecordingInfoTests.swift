import Foundation
import Testing

@testable import CaptivKit

/// The given info's JSON, read back as a dictionary to compare without depending on key order or spacing.
private func jsonObject(_ info: RecordingInfo) throws -> NSDictionary {
  let data = try info.jsonData(timeZone: try #require(TimeZone(secondsFromGMT: 7 * 3600)))
  return try #require(try JSONSerialization.jsonObject(with: data) as? NSDictionary)
}

/// 2026-12-26 14:05:33.5 in UTC+7, exact in binary so its milliseconds print without rounding.
private let startedAt = Date(timeIntervalSince1970: 1_798_268_733.5)

@Test func recordingInfoSavesVersionOneLayout() throws {
  let info = RecordingInfo(
    startedAt: startedAt,
    console: RecordingInfo.Console(start: 0),
    player: RecordingInfo.Player(
      start: 0.25,
      camera: RecordingInfo.Camera(
        placement: CameraPlacement(x: 1, y: 0.5, width: 0.25), mirrored: true)
    )
  )
  #expect(
    try jsonObject(info)
      == [
        "version": 1,
        "startedAt": "2026-12-26T14:05:33.500+07:00",
        "console": ["start": 0],
        "player": [
          "start": 0.25,
          "camera": ["x": 1, "y": 0.5, "width": 0.25, "mirrored": true],
        ],
      ])
}

@Test func recordingInfoLeavesOutWhatWasNotRecorded() throws {
  #expect(
    try jsonObject(RecordingInfo(startedAt: startedAt))
      == ["version": 1, "startedAt": "2026-12-26T14:05:33.500+07:00"])
  #expect(
    try jsonObject(RecordingInfo(startedAt: startedAt, player: RecordingInfo.Player(start: 0.5)))
      == [
        "version": 1, "startedAt": "2026-12-26T14:05:33.500+07:00", "player": ["start": 0.5],
      ])
}

@Test func recordingInfoReadsWhatItSaved() throws {
  let info = RecordingInfo(
    startedAt: startedAt,
    console: RecordingInfo.Console(start: -0.25),
    player: RecordingInfo.Player(
      start: 0.5,
      camera: RecordingInfo.Camera(
        placement: CameraPlacement(x: 0, y: 0.5, width: 0.4), mirrored: false)
    )
  )
  #expect(RecordingInfo(json: try info.jsonData()) == info)
}

@Test func recordingInfoReadsPlayerWithoutCameraAndNoConsole() throws {
  let info = RecordingInfo(startedAt: startedAt, player: RecordingInfo.Player(start: 0.5))
  #expect(RecordingInfo(json: try info.jsonData()) == info)
}

@Test(arguments: [
  "not json",
  #"{"startedAt": "2026-12-26T14:05:33.500+07:00"}"#,
  #"{"version": 2, "startedAt": "2026-12-26T14:05:33.500+07:00"}"#,
  #"{"version": 1}"#,
  #"{"version": 1, "startedAt": "yesterday"}"#,
  #"{"version": 1, "startedAt": "2026-12-26T14:05:33.500+07:00", "console": {"start": "soon"}}"#,
  #"{"version": 1, "startedAt": "2026-12-26T14:05:33.500+07:00", "player": {"camera": null}}"#,
  #"""
  {
    "version": 1, "startedAt": "2026-12-26T14:05:33.500+07:00",
    "player": {"start": 0, "camera": {"x": 0, "y": 0.5, "mirrored": false}}
  }
  """#,
])
func recordingInfoDoesNotReadInfoItCannotFullyRead(json: String) {
  #expect(RecordingInfo(json: Data(json.utf8)) == nil)
}
