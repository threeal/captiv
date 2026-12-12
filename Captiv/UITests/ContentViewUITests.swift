import XCTest

nonisolated final class ContentViewUITests: XCTestCase {
  @MainActor func testShowsNoCaptureDeviceWithoutInputs() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_AUDIO_INPUTS"] = ""
    app.launchEnvironment["CAPTIV_VIDEO_INPUTS"] = ""
    app.launch()

    XCTAssert(app.staticTexts["No capture device connected."].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["Stop"].exists)
  }

  @MainActor func testSelectingAudioInput() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_AUDIO_INPUTS"] = "Capture Card,MacBook Air Microphone"
    app.launch()

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssert(app.otherElements["Audio level"].exists)
    XCTAssertEqual(picker.value as? String, "Capture Card")

    picker.click()
    app.menuItems["MacBook Air Microphone"].click()
    XCTAssertEqual(picker.value as? String, "MacBook Air Microphone")
  }

  @MainActor func testSelectingVideoInput() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_VIDEO_INPUTS"] = "Capture Card,FaceTime HD Camera"
    app.launch()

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
    XCTAssert(app.buttons["Stop"].exists)
  }

  @MainActor func testStoppingAndResumingPlayback() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_AUDIO_INPUTS"] = "Capture Card"
    app.launch()

    let stop = app.buttons["Stop"]
    XCTAssert(stop.waitForExistence(timeout: 5))
    stop.click()

    let play = app.buttons["Play"]
    XCTAssert(play.waitForExistence(timeout: 5))
    play.click()
    XCTAssert(app.buttons["Stop"].waitForExistence(timeout: 5))
  }

  @MainActor func testExplainsDeniedMicrophoneAccess() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_AUDIO_INPUTS"] = "Capture Card"
    app.launchEnvironment["CAPTIV_MICROPHONE_ACCESS"] = "denied"
    app.launch()

    let text = "Captiv needs microphone access to play the capture card's audio."
    XCTAssert(app.staticTexts[text].waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)
    XCTAssertFalse(app.popUpButtons.firstMatch.exists)
  }

  @MainActor func testExplainsDeniedCameraAccess() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_VIDEO_INPUTS"] = "Capture Card"
    app.launchEnvironment["CAPTIV_CAMERA_ACCESS"] = "denied"
    app.launch()

    let text = "Captiv needs camera access to show the capture card's picture."
    XCTAssert(app.staticTexts[text].waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)
    XCTAssertFalse(app.popUpButtons.firstMatch.exists)
  }
}
