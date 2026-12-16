import XCTest

nonisolated final class ContentViewUITests: XCTestCase {
  /// Launches Captiv with the given environment, hiding the pointer after a second of stillness.
  @MainActor private func launch(_ environment: [String: String]) -> XCUIApplication {
    let app = XCUIApplication()
    // Numbers like "44.1 kHz" are written in the app's locale, so fix it to keep the names the tests look for.
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = environment
    app.launchEnvironment["CAPTIV_POINTER_HIDE_DELAY"] = "1"
    app.launch()
    return app
  }

  /// Clicks the picture near the window's top-left corner, outside the panel.
  @MainActor private func clickPicture(of app: XCUIApplication) {
    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.5)).click()
  }

  @MainActor func testShowsNoCaptureDeviceWithoutInputs() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "",
      "CAPTIV_VIDEO_INPUTS": "",
    ])

    XCTAssert(app.staticTexts["No capture device connected."].waitForExistence(timeout: 5))
    XCTAssertFalse(app.popUpButtons.firstMatch.exists)
    XCTAssertFalse(app.sliders["Quality"].exists)
  }

  @MainActor func testSelectingAudioInputAndFormat() {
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
    XCTAssertFalse(app.otherElements["Audio level"].exists)
  }

  @MainActor func testSelectingMicrophoneShowsItsLevel() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card,MacBook Air Microphone"
    ])

    let picker = app.popUpButtons["Microphone input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    XCTAssertEqual(picker.value as? String, "None")
    XCTAssertFalse(app.otherElements["Microphone level"].exists)

    picker.click()
    app.menuItems["MacBook Air Microphone"].click()
    XCTAssertEqual(picker.value as? String, "MacBook Air Microphone")
    XCTAssert(app.otherElements["Microphone level"].exists)
    XCTAssertEqual(app.popUpButtons["Audio input"].value as? String, "Capture Card")

    picker.click()
    app.menuItems["None"].click()
    XCTAssertFalse(app.otherElements["Microphone level"].exists)

    picker.click()
    app.menuItems["MacBook Air Microphone"].click()
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(picker.waitForNonExistence(timeout: 5))
    XCTAssert(app.otherElements["Microphone level"].exists)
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
    app.menuItems["MacBook Air Microphone"].click()
    let channels = app.popUpButtons["Microphone channels"]
    let bitDepth = app.popUpButtons["Microphone bit depth"]
    XCTAssertEqual(sampleRate.value as? String, "48 kHz")
    XCTAssertEqual(channels.value as? String, "Stereo")
    XCTAssertEqual(bitDepth.value as? String, "16-bit")

    bitDepth.click()
    app.menuItems["24-bit"].click()
    XCTAssertEqual(bitDepth.value as? String, "24-bit")

    channels.click()
    app.menuItems["Mono"].click()
    XCTAssertEqual(channels.value as? String, "Mono")

    sampleRate.click()
    app.menuItems["44.1 kHz"].click()
    XCTAssertEqual(sampleRate.value as? String, "44.1 kHz")
    XCTAssertEqual(app.popUpButtons["Sample rate"].value as? String, "48 kHz")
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

    // Leaves the video input's mode pickers out, so the camera's fit in the panel.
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
    XCTAssert(preview.waitForExistence(timeout: 5))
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

    picker.click()
    picker.menuItems["None"].click()
    XCTAssertEqual(picker.value as? String, "None")
    XCTAssert(preview.waitForNonExistence(timeout: 5))
    XCTAssertFalse(encoding.exists)
    XCTAssertFalse(mirror.exists)
  }

  @MainActor func testMovingResizingAndClickingCameraPreview() {
    let app = launch([
      "CAPTIV_VIDEO_INPUTS": "Capture Card,FaceTime HD Camera"
    ])

    let picker = app.popUpButtons["Camera input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    picker.click()
    picker.menuItems["FaceTime HD Camera"].click()
    let preview = app.descendants(matching: .any)["Camera preview"].firstMatch
    XCTAssert(preview.waitForExistence(timeout: 5))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(picker.waitForNonExistence(timeout: 5))

    let window = app.windows.firstMatch
    let start = preview.frame
    preview.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click(
      forDuration: 0.2,
      thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2)))
    let moved = preview.frame
    XCTAssertLessThan(moved.midX, start.midX)
    XCTAssertLessThan(moved.midY, start.midY)
    XCTAssertEqual(moved.width, start.width, accuracy: 1)
    XCTAssertFalse(picker.exists)

    preview.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
      .withOffset(CGVector(dx: -4, dy: -4))
      .click(
        forDuration: 0.2,
        thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.8)))
    let resized = preview.frame
    XCTAssertGreaterThan(resized.width, moved.width)
    XCTAssertEqual(resized.minX, moved.minX, accuracy: 1)
    XCTAssertEqual(resized.minY, moved.minY, accuracy: 1)

    preview.click()
    XCTAssert(picker.waitForExistence(timeout: 5))
  }

  @MainActor func testExplainsDeniedMicrophoneAccess() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card",
      "CAPTIV_MICROPHONE_ACCESS": "denied",
    ])

    let text = app.staticTexts["Captiv needs microphone access to play the capture card's audio."]
    XCTAssert(text.waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)

    // The input stays choosable, and choosing none leaves nothing that needs the access.
    let picker = app.popUpButtons["Audio input"]
    XCTAssertEqual(picker.value as? String, "Capture Card")
    picker.click()
    picker.menuItems["None"].click()
    XCTAssert(text.waitForNonExistence(timeout: 5))
    XCTAssertFalse(app.links["Open Privacy & Security Settings"].exists)

    // The microphone says the same once one is chosen.
    let microphonePicker = app.popUpButtons["Microphone input"]
    XCTAssertEqual(microphonePicker.value as? String, "None")
    microphonePicker.click()
    microphonePicker.menuItems["Capture Card"].click()
    let microphoneText = app.staticTexts[
      "Captiv needs microphone access to record your microphone."]
    XCTAssert(microphoneText.waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)
  }

  @MainActor func testExplainsDeniedCameraAccess() {
    let app = launch([
      "CAPTIV_VIDEO_INPUTS": "Capture Card",
      "CAPTIV_CAMERA_ACCESS": "denied",
    ])

    let text = app.staticTexts["Captiv needs camera access to show the capture card's picture."]
    XCTAssert(text.waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)

    // The input stays choosable, and choosing none leaves nothing that needs the access.
    let picker = app.popUpButtons["Video input"]
    XCTAssertEqual(picker.value as? String, "Capture Card")
    picker.click()
    picker.menuItems["None"].click()
    XCTAssert(text.waitForNonExistence(timeout: 5))
    XCTAssertFalse(app.links["Open Privacy & Security Settings"].exists)

    // The camera says the same once one is chosen.
    let cameraPicker = app.popUpButtons["Camera input"]
    XCTAssertEqual(cameraPicker.value as? String, "None")
    cameraPicker.click()
    cameraPicker.menuItems["Capture Card"].click()
    let cameraText = app.staticTexts["Captiv needs camera access to show your camera."]
    XCTAssert(cameraText.waitForExistence(timeout: 5))
    XCTAssert(app.links["Open Privacy & Security Settings"].exists)
  }

  @MainActor func testHidingPanelWithEscapeAndShowingWithClick() {
    let app = launch(["CAPTIV_VIDEO_INPUTS": "Capture Card"])

    let picker = app.popUpButtons["Video input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(picker.waitForNonExistence(timeout: 5))

    // Moving the mouse no longer shows the panel, and lets the pointer hide once still.
    app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4)).hover()
    Thread.sleep(forTimeInterval: 2)
    XCTAssertFalse(picker.exists)

    clickPicture(of: app)
    XCTAssert(picker.waitForExistence(timeout: 5))
  }

  @MainActor func testHidingPanelByClickingOutsideAndShowingWithCommandComma() {
    let app = launch(["CAPTIV_VIDEO_INPUTS": "Capture Card"])

    let picker = app.popUpButtons["Video input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    clickPicture(of: app)
    XCTAssert(picker.waitForNonExistence(timeout: 5))
    app.typeKey(",", modifierFlags: .command)
    XCTAssert(picker.waitForExistence(timeout: 5))
  }

  @MainActor func testHidingPanelWithoutVideo() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssert(picker.waitForNonExistence(timeout: 5))
    clickPicture(of: app)
    XCTAssert(picker.waitForExistence(timeout: 5))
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

    XCTAssert(app.popUpButtons["Audio input"].waitForExistence(timeout: 5))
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

    // Closing the window asks the same way, and stopping the recording quits.
    app.windows.firstMatch.buttons[XCUIIdentifierCloseWindow].click()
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

  @MainActor func testTogglingRecordingWithKey() {
    let app = launch(["CAPTIV_AUDIO_INPUTS": "Capture Card"])

    let picker = app.popUpButtons["Audio input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    let quality = app.sliders["Quality"]

    let indicator = app.descendants(matching: .any)["Recording indicator"].firstMatch
    XCTAssertFalse(indicator.exists)

    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForExistence(timeout: 5))
    XCTAssertFalse(picker.isEnabled)
    XCTAssertFalse(quality.isEnabled)

    app.typeKey("r", modifierFlags: [])
    XCTAssert(indicator.waitForNonExistence(timeout: 5))
    XCTAssert(picker.isEnabled)

    // With nothing to record, the key says so instead.
    picker.click()
    picker.menuItems["None"].click()
    app.typeKey("r", modifierFlags: [])
    XCTAssert(app.staticTexts["Nothing to record"].waitForExistence(timeout: 5))
    XCTAssertFalse(indicator.exists)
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
