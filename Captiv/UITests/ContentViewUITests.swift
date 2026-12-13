import XCTest

nonisolated final class ContentViewUITests: XCTestCase {
  /// Launches Captiv with the given environment, keeping the controls from hiding on their own unless it sets
  /// `CAPTIV_CONTROLS_HIDE_DELAY`.
  @MainActor private func launch(_ environment: [String: String]) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment = environment.merging(["CAPTIV_CONTROLS_HIDE_DELAY": "600"]) { given, _ in
      given
    }
    app.launch()
    return app
  }

  @MainActor func testShowsNoCaptureDeviceWithoutInputs() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "",
      "CAPTIV_VIDEO_INPUTS": "",
    ])

    XCTAssert(app.staticTexts["No capture device connected."].waitForExistence(timeout: 5))
    XCTAssertFalse(app.popUpButtons.firstMatch.exists)
  }

  @MainActor func testSelectingAudioInput() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card,MacBook Air Microphone"
    ])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssert(app.otherElements["Audio level"].exists)
    XCTAssertEqual(picker.value as? String, "Capture Card")

    picker.click()
    app.menuItems["MacBook Air Microphone"].click()
    XCTAssertEqual(picker.value as? String, "MacBook Air Microphone")
  }

  @MainActor func testSelectingVideoInput() {
    let app = launch([
      "CAPTIV_VIDEO_INPUTS": "Capture Card,FaceTime HD Camera"
    ])

    let picker = app.popUpButtons["Video input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssertFalse(app.popUpButtons["Audio input"].exists)
    XCTAssertEqual(picker.value as? String, "Capture Card")

    picker.click()
    app.menuItems["FaceTime HD Camera"].click()
    XCTAssertEqual(picker.value as? String, "FaceTime HD Camera")

    let mode = app.popUpButtons["Video mode"]
    XCTAssertEqual(mode.value as? String, "YUV 4:2:0, 1920×1080, 60 fps")
    mode.click()
    app.menuItems["YUV 4:2:0, 1280×720, 60 fps"].click()
    XCTAssertEqual(mode.value as? String, "YUV 4:2:0, 1280×720, 60 fps")

    picker.click()
    app.menuItems["None"].click()
    XCTAssertEqual(picker.value as? String, "None")
    XCTAssertFalse(mode.exists)
  }

  @MainActor func testExplainsDeniedMicrophoneAccess() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card",
      "CAPTIV_MICROPHONE_ACCESS": "denied",
    ])

    let text = "Captiv needs microphone access to play the capture card's audio."
    XCTAssert(app.staticTexts[text].waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)
    XCTAssertFalse(app.popUpButtons.firstMatch.exists)
  }

  @MainActor func testExplainsDeniedCameraAccess() {
    let app = launch([
      "CAPTIV_VIDEO_INPUTS": "Capture Card",
      "CAPTIV_CAMERA_ACCESS": "denied",
    ])

    let text = "Captiv needs camera access to show the capture card's picture."
    XCTAssert(app.staticTexts[text].waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)
    XCTAssertFalse(app.popUpButtons.firstMatch.exists)
  }

  @MainActor func testControlsHideOnTheirOwnAndReturnWhenMouseMoves() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card",
      "CAPTIV_CONTROLS_HIDE_DELAY": "3",
    ])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssert(picker.waitForNonExistence(timeout: 10))

    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3)).hover()
    XCTAssert(picker.waitForExistence(timeout: 5))
  }

  @MainActor func testTogglingControlsWithKey() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    app.typeKey("h", modifierFlags: [])
    XCTAssert(picker.waitForNonExistence(timeout: 5))
    app.typeKey("h", modifierFlags: [])
    XCTAssert(picker.waitForExistence(timeout: 5))
  }

  @MainActor func testHidingControlsByClickingPicture() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).click()
    XCTAssert(picker.waitForNonExistence(timeout: 5))
  }

  @MainActor func testClosingWindowQuits() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    let window = app.windows.firstMatch
    XCTAssert(window.waitForExistence(timeout: 5))
    window.buttons[XCUIIdentifierCloseWindow].click()
    XCTAssert(app.wait(for: .notRunning, timeout: 10))
  }

  @MainActor func testTogglingRecordingWithKey() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    let indicator = app.descendants(matching: .any)["Recording"].firstMatch
    XCTAssertFalse(indicator.exists)

    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForExistence(timeout: 5))
    XCTAssertFalse(picker.isEnabled)

    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForNonExistence(timeout: 5))
    XCTAssert(picker.isEnabled)
  }

  @MainActor func testSavingScreenshotWithKey() {
    let app = launch(["CAPTIV_VIDEO_INPUTS": "Capture Card"])

    XCTAssert(app.popUpButtons["Video input"].waitForExistence(timeout: 5))
    let confirmation = app.staticTexts["Screenshot saved"]
    XCTAssertFalse(confirmation.exists)

    app.typeKey("s", modifierFlags: [])
    XCTAssert(confirmation.waitForExistence(timeout: 5))
    XCTAssert(confirmation.waitForNonExistence(timeout: 5))
  }
}
