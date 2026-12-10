import XCTest

nonisolated final class ContentViewUITests: XCTestCase {
  @MainActor func testShowsNoCaptureDeviceWithoutInputs() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_AUDIO_INPUTS"] = ""
    app.launch()

    XCTAssert(app.staticTexts["No capture device connected."].waitForExistence(timeout: 5))
  }

  @MainActor func testSelectingAudioInput() {
    let app = XCUIApplication()
    app.launchEnvironment["CAPTIV_AUDIO_INPUTS"] = "Capture Card,MacBook Air Microphone"
    app.launch()

    let picker = app.popUpButtons.firstMatch
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssert(app.otherElements["Audio level"].exists)
    XCTAssertEqual(picker.value as? String, "Capture Card")

    picker.click()
    app.menuItems["MacBook Air Microphone"].click()
    XCTAssertEqual(picker.value as? String, "MacBook Air Microphone")
  }
}
