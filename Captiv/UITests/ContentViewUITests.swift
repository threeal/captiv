import XCTest

nonisolated final class ContentViewUITests: XCTestCase {
  /// Launches Captiv with the given environment, hiding the monitor's controls after 3 seconds of stillness, long enough
  /// to find them once they show.
  @MainActor private func launch(_ environment: [String: String]) -> XCUIApplication {
    let app = XCUIApplication()
    // Numbers like "44.1 kHz" are written in the app's locale, so fix it to keep the names the tests look for.
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = environment
    app.launchEnvironment["CAPTIV_POINTER_HIDE_DELAY"] = "3"
    app.launch()
    return app
  }

  /// Starts monitoring from the setup page.
  @MainActor private func startMonitoring(_ app: XCUIApplication) {
    let start = app.buttons["Start"]
    XCTAssert(start.waitForExistence(timeout: 5))
    start.click()
    XCTAssert(start.waitForNonExistence(timeout: 5))
  }

  /// Moves the pointer over the monitor to show its controls, then goes back to setup.
  @MainActor private func leaveMonitor(_ app: XCUIApplication) {
    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).hover()
    let back = app.buttons["Back"]
    XCTAssert(back.waitForExistence(timeout: 5))
    back.click()
    XCTAssert(app.buttons["Start"].waitForExistence(timeout: 5))
  }

  @MainActor func testShowsNoCaptureDeviceWithoutInputs() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "",
      "CAPTIV_VIDEO_INPUTS": "",
    ])

    XCTAssert(app.staticTexts["No capture device is connected."].waitForExistence(timeout: 5))
    XCTAssertFalse(app.popUpButtons.firstMatch.exists)
    XCTAssertFalse(app.sliders["Quality"].exists)
  }

  @MainActor func testSelectingAudioInputAndFormat() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card,MacBook Air Microphone"
    ])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssertEqual(picker.value as? String, "Capture Card")

    picker.click()
    app.menuItems["MacBook Air Microphone"].click()
    XCTAssertEqual(picker.value as? String, "MacBook Air Microphone")

    let sampleRate = app.popUpButtons["Sample rate"]
    let channels = app.popUpButtons["Channels"]
    let bitDepth = app.popUpButtons["Bit depth"]
    XCTAssertEqual(sampleRate.value as? String, "48 kHz")
    XCTAssertEqual(channels.value as? String, "Stereo")
    XCTAssertEqual(bitDepth.value as? String, "16-bit")

    bitDepth.click()
    app.menuItems["24-bit"].click()
    XCTAssertEqual(bitDepth.value as? String, "24-bit")

    channels.click()
    app.menuItems["Mono"].click()
    XCTAssertEqual(channels.value as? String, "Mono")
    XCTAssertEqual(bitDepth.value as? String, "16-bit")

    sampleRate.click()
    app.menuItems["44.1 kHz"].click()
    XCTAssertEqual(sampleRate.value as? String, "44.1 kHz")
    XCTAssertEqual(channels.value as? String, "Stereo")

    picker.click()
    app.menuItems["None"].click()
    XCTAssertEqual(picker.value as? String, "None")
    XCTAssertFalse(sampleRate.exists)
  }

  @MainActor func testMonitorShowsAudioAndMicrophoneLevels() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card,MacBook Air Microphone"
    ])

    let picker = app.popUpButtons["Microphone input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssertEqual(picker.value as? String, "None")
    XCTAssertFalse(app.otherElements["Audio level"].exists)

    startMonitoring(app)
    let level = app.otherElements["Audio level"]
    XCTAssert(level.waitForExistence(timeout: 5))
    XCTAssertFalse(app.otherElements["Microphone level"].exists)

    // The levels hide along with the controls, but stay while recording.
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(level.waitForNonExistence(timeout: 5))
    app.typeKey("r", modifierFlags: [])
    XCTAssert(level.waitForExistence(timeout: 5))
    app.typeKey("r", modifierFlags: [])

    leaveMonitor(app)
    picker.click()
    app.menuItems["MacBook Air Microphone"].click()
    XCTAssertEqual(picker.value as? String, "MacBook Air Microphone")
    XCTAssertEqual(app.popUpButtons["Audio input"].value as? String, "Capture Card")

    startMonitoring(app)
    XCTAssert(app.otherElements["Microphone level"].waitForExistence(timeout: 5))
    XCTAssert(app.otherElements["Audio level"].exists)
  }

  @MainActor func testSelectingMicrophoneMode() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card,MacBook Air Microphone"
    ])

    let picker = app.popUpButtons["Microphone input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    let sampleRate = app.popUpButtons["Microphone sample rate"]
    XCTAssertFalse(sampleRate.exists)

    picker.click()
    picker.menuItems["MacBook Air Microphone"].click()
    let channels = app.popUpButtons["Microphone channels"]
    let bitDepth = app.popUpButtons["Microphone bit depth"]
    XCTAssertEqual(sampleRate.value as? String, "48 kHz")
    XCTAssertEqual(channels.value as? String, "Stereo")
    XCTAssertEqual(bitDepth.value as? String, "16-bit")

    bitDepth.click()
    bitDepth.menuItems["24-bit"].click()
    XCTAssertEqual(bitDepth.value as? String, "24-bit")

    channels.click()
    channels.menuItems["Mono"].click()
    XCTAssertEqual(channels.value as? String, "Mono")

    sampleRate.click()
    sampleRate.menuItems["44.1 kHz"].click()
    XCTAssertEqual(sampleRate.value as? String, "44.1 kHz")
    // Matched by identifier alone, since the microphone's pop-up shares its label.
    let audioSampleRate = app.popUpButtons
      .matching(NSPredicate(format: "identifier == 'Sample rate'")).element
    XCTAssertEqual(audioSampleRate.value as? String, "48 kHz")
  }

  @MainActor func testSelectingVideoInputAndMode() {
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

    let encoding = app.popUpButtons["Encoding"]
    let resolution = app.popUpButtons["Resolution"]
    let frameRate = app.popUpButtons["Frame rate"]
    XCTAssertEqual(encoding.value as? String, "YUV 4:2:0")
    XCTAssertEqual(resolution.value as? String, "1920×1080")
    XCTAssertEqual(frameRate.value as? String, "60 fps")

    frameRate.click()
    app.menuItems["30 fps"].click()
    XCTAssertEqual(frameRate.value as? String, "30 fps")

    encoding.click()
    app.menuItems["MJPEG"].click()
    XCTAssertEqual(encoding.value as? String, "MJPEG")
    XCTAssertEqual(resolution.value as? String, "1920×1080")
    XCTAssertEqual(frameRate.value as? String, "30 fps")

    resolution.click()
    app.menuItems["1280×720"].click()
    XCTAssertEqual(resolution.value as? String, "1280×720")
    XCTAssertEqual(frameRate.value as? String, "60 fps")

    picker.click()
    app.menuItems["None"].click()
    XCTAssertEqual(picker.value as? String, "None")
    XCTAssertFalse(encoding.exists)
  }

  @MainActor func testSelectingCameraShowsItsPreview() {
    let app = launch([
      "CAPTIV_VIDEO_INPUTS": "Capture Card,FaceTime HD Camera"
    ])

    // Leaves the video input's mode pickers out, so the camera's fit in the window.
    let videoPicker = app.popUpButtons["Video input"]
    XCTAssert(videoPicker.waitForExistence(timeout: 5))
    videoPicker.click()
    videoPicker.menuItems["None"].click()

    let picker = app.popUpButtons["Camera input"]
    XCTAssertEqual(picker.value as? String, "None")
    let preview = app.descendants(matching: .any)["Camera preview"].firstMatch
    XCTAssertFalse(preview.exists)
    let encoding = app.popUpButtons["Camera encoding"]
    let resolution = app.popUpButtons["Camera resolution"]
    let frameRate = app.popUpButtons["Camera frame rate"]
    let mirror = app.descendants(matching: .any)["Mirror camera"].firstMatch
    XCTAssertFalse(encoding.exists)
    XCTAssertFalse(mirror.exists)

    picker.click()
    picker.menuItems["FaceTime HD Camera"].click()
    XCTAssertEqual(picker.value as? String, "FaceTime HD Camera")
    XCTAssertEqual(encoding.value as? String, "YUV 4:2:0")
    XCTAssertEqual(resolution.value as? String, "1920×1080")
    XCTAssertEqual(frameRate.value as? String, "60 fps")

    frameRate.click()
    frameRate.menuItems["30 fps"].click()
    XCTAssertEqual(frameRate.value as? String, "30 fps")

    encoding.click()
    encoding.menuItems["MJPEG"].click()
    XCTAssertEqual(encoding.value as? String, "MJPEG")

    resolution.click()
    resolution.menuItems["1280×720"].click()
    XCTAssertEqual(resolution.value as? String, "1280×720")
    XCTAssertEqual(frameRate.value as? String, "60 fps")

    XCTAssertEqual(mirror.value as? Int, 1)
    mirror.click()
    XCTAssertEqual(mirror.value as? Int, 0)

    startMonitoring(app)
    XCTAssert(preview.waitForExistence(timeout: 5))

    leaveMonitor(app)
    picker.click()
    picker.menuItems["None"].click()
    XCTAssertEqual(picker.value as? String, "None")
    XCTAssertFalse(encoding.exists)
    XCTAssertFalse(mirror.exists)
    startMonitoring(app)
    XCTAssertFalse(preview.exists)
  }

  @MainActor func testMovingAndResizingCameraPreview() {
    let app = launch([
      "CAPTIV_VIDEO_INPUTS": "Capture Card,FaceTime HD Camera"
    ])

    let picker = app.popUpButtons["Camera input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    picker.click()
    picker.menuItems["FaceTime HD Camera"].click()
    startMonitoring(app)
    let preview = app.descendants(matching: .any)["Camera preview"].firstMatch
    XCTAssert(preview.waitForExistence(timeout: 5))

    let window = app.windows.firstMatch
    let start = preview.frame
    preview.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click(
      forDuration: 0.2,
      thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2)))
    let moved = preview.frame
    XCTAssertLessThan(moved.midX, start.midX)
    XCTAssertLessThan(moved.midY, start.midY)
    XCTAssertEqual(moved.width, start.width, accuracy: 1)

    // The corners only resize while the controls show, which moving onto them does.
    let corner = preview.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
      .withOffset(CGVector(dx: -4, dy: -4))
    corner.hover()
    corner
      .click(
        forDuration: 0.2,
        thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.8)))
    let resized = preview.frame
    XCTAssertGreaterThan(resized.width, moved.width)
    XCTAssertEqual(resized.minX, moved.minX, accuracy: 1)
    XCTAssertEqual(resized.minY, moved.minY, accuracy: 1)

    // Clicking it without dragging hides the controls, like a click on the picture.
    let back = app.buttons["Back"]
    XCTAssert(back.exists)
    preview.click()
    XCTAssert(back.waitForNonExistence(timeout: 5))
    XCTAssertEqual(preview.frame, resized)
  }

  @MainActor func testStartingSaysWhenMicrophoneAccessIsDenied() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card",
      "CAPTIV_MICROPHONE_ACCESS": "denied",
    ])

    XCTAssert(app.popUpButtons["Audio input"].waitForExistence(timeout: 5))
    let start = app.buttons["Start"]
    start.click()
    let alert = app.sheets.firstMatch
    XCTAssert(alert.staticTexts["No microphone access"].waitForExistence(timeout: 5))
    alert.buttons["Cancel"].click()
    XCTAssert(alert.waitForNonExistence(timeout: 5))
    XCTAssert(start.exists)

    // Opening System Settings stays on the setup page too.
    start.click()
    XCTAssert(alert.waitForExistence(timeout: 5))
    alert.buttons["Open System Settings"].click()
    XCTAssert(alert.waitForNonExistence(timeout: 5))
    XCTAssert(start.exists)
  }

  @MainActor func testStartingAnywayWithoutAccessSaysSoOnTheMonitor() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card",
      "CAPTIV_VIDEO_INPUTS": "Capture Card",
      "CAPTIV_MICROPHONE_ACCESS": "denied",
      "CAPTIV_CAMERA_ACCESS": "denied",
    ])

    XCTAssert(app.popUpButtons["Video input"].waitForExistence(timeout: 5))
    app.buttons["Start"].click()
    let alert = app.sheets.firstMatch
    XCTAssert(alert.staticTexts["No camera or microphone access"].waitForExistence(timeout: 5))
    alert.buttons["Start Anyway"].click()
    XCTAssert(app.staticTexts["No camera access"].waitForExistence(timeout: 5))
    XCTAssert(app.staticTexts["No microphone access"].exists)
  }

  @MainActor func testEscapeAndClicksShowAndHideControls() {
    let app = launch(["CAPTIV_VIDEO_INPUTS": "Capture Card"])

    startMonitoring(app)
    let back = app.buttons["Back"]
    XCTAssert(back.waitForExistence(timeout: 5))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(back.waitForNonExistence(timeout: 5))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(back.waitForExistence(timeout: 5))

    // Moving onto the picture keeps them showing until the click hides them, and another click without moving shows
    // them again.
    let picture = app.windows.firstMatch.coordinate(
      withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
    picture.click()
    XCTAssert(back.waitForNonExistence(timeout: 5))
    picture.click()
    XCTAssert(back.waitForExistence(timeout: 5))
    back.click()
    XCTAssert(app.buttons["Start"].waitForExistence(timeout: 5))
    XCTAssert(app.popUpButtons["Video input"].exists)
  }

  @MainActor func testControlsShowWhilePointerMovesAndHideOnceStill() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    startMonitoring(app)
    let back = app.buttons["Back"]
    XCTAssert(back.waitForExistence(timeout: 5))
    XCTAssert(back.waitForNonExistence(timeout: 10))

    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.6)).hover()
    XCTAssert(back.waitForExistence(timeout: 5))
  }

  @MainActor func testClosingWindowQuits() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    let window = app.windows.firstMatch
    XCTAssert(window.waitForExistence(timeout: 5))
    window.buttons[XCUIIdentifierCloseWindow].click()
    XCTAssert(app.wait(for: .notRunning, timeout: 10))
  }

  @MainActor func testQuittingOrClosingWhileRecordingAsksFirst() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    startMonitoring(app)
    let indicator = app.descendants(matching: .any)["Recording indicator"].firstMatch
    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForExistence(timeout: 5))

    // Quitting asks first, and keeping the recording goes on recording.
    app.typeKey("q", modifierFlags: .command)
    let keep = app.sheets.buttons["Keep Recording"]
    XCTAssert(keep.waitForExistence(timeout: 5))
    keep.click()
    XCTAssert(keep.waitForNonExistence(timeout: 5))
    XCTAssert(indicator.exists)

    // Closing the window, whose buttons show with the controls, asks the same way, and stopping the recording quits.
    let window = app.windows.firstMatch
    window.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).hover()
    let close = window.buttons[XCUIIdentifierCloseWindow]
    XCTAssert(close.waitForExistence(timeout: 5))
    close.click()
    let quit = app.sheets.buttons["Stop Recording and Quit"]
    XCTAssert(quit.waitForExistence(timeout: 5))
    quit.click()
    XCTAssert(app.wait(for: .notRunning, timeout: 10))
  }

  @MainActor func testShowsRecordingQuality() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    XCTAssert(app.sliders["Quality"].waitForExistence(timeout: 5))
    XCTAssertEqual(app.staticTexts["Quality value"].value as? String, "95")
  }

  @MainActor func testTogglingRecordingWithKeyAndStoppingItByLeaving() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    startMonitoring(app)
    let indicator = app.descendants(matching: .any)["Recording indicator"].firstMatch
    XCTAssertFalse(indicator.exists)

    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForExistence(timeout: 5))
    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForNonExistence(timeout: 5))

    // Leaving while recording asks first, and staying keeps recording.
    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForExistence(timeout: 5))
    let back = app.buttons["Back"]
    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).hover()
    XCTAssert(back.waitForExistence(timeout: 5))
    back.click()
    let stop = app.sheets.buttons["Stop Recording"]
    XCTAssert(stop.waitForExistence(timeout: 5))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(stop.waitForNonExistence(timeout: 5))
    XCTAssert(indicator.exists)

    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.6)).hover()
    XCTAssert(back.waitForExistence(timeout: 5))
    back.click()
    XCTAssert(stop.waitForExistence(timeout: 5))
    stop.click()
    XCTAssert(app.buttons["Start"].waitForExistence(timeout: 5))
    XCTAssertFalse(indicator.exists)

    // With nothing to record, the key says so instead.
    let picker = app.popUpButtons["Audio input"]
    picker.click()
    picker.menuItems["None"].click()
    startMonitoring(app)
    app.typeKey("r", modifierFlags: [])
    XCTAssert(app.staticTexts["Nothing to record"].waitForExistence(timeout: 5))
    XCTAssertFalse(indicator.exists)
  }

  @MainActor func testSavingScreenshotWithKey() {
    let app = launch(["CAPTIV_VIDEO_INPUTS": "Capture Card"])

    startMonitoring(app)
    let confirmation = app.staticTexts["Screenshot saved"]
    XCTAssertFalse(confirmation.exists)

    app.typeKey("s", modifierFlags: [])
    XCTAssert(confirmation.waitForExistence(timeout: 5))
    XCTAssert(confirmation.waitForNonExistence(timeout: 5))
  }
}
