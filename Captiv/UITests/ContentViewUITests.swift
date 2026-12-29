import XCTest

/// Drives only what needs the running app: keys, clicks and drags, an alert's buttons, and closing the window. Each
/// test goes through as much as it can in one launch, since launching takes longer than most steps.
nonisolated final class ContentViewUITests: XCTestCase {
  /// Launches Captiv with the given environment, keeping the monitor's controls showing while the pointer stays still,
  /// so the tests find them without moving it.
  @MainActor private func launch(_ environment: [String: String]) -> XCUIApplication {
    let app = XCUIApplication()
    // Text is written in the app's language and locale, so fix them to keep the names the tests look for.
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment = environment
    app.launchEnvironment["CAPTIV_POINTER_HIDE_DELAY"] = "600"
    app.launch()
    return app
  }

  @MainActor func testMonitoringAndQuittingWhileRecording() {
    let app = launch([
      "CAPTIV_VIDEO_INPUTS": "Capture Card,FaceTime HD Camera"
    ])

    let picker = app.popUpButtons["Camera input"]
    XCTAssert(picker.waitForExistence(timeout: 5))
    picker.click()
    picker.menuItems["FaceTime HD Camera"].click()
    let start = app.buttons["Start"]
    start.click()
    XCTAssert(start.waitForNonExistence(timeout: 5))

    // Dragging the camera preview moves it.
    let preview = app.descendants(matching: .any)["Camera preview"].firstMatch
    XCTAssert(preview.waitForExistence(timeout: 5))
    let window = app.windows.firstMatch
    let unmoved = preview.frame
    preview.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click(
      forDuration: 0.2,
      thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2)))
    let moved = preview.frame
    XCTAssertLessThan(moved.midX, unmoved.midX)
    XCTAssertLessThan(moved.midY, unmoved.midY)

    // A click on the picture hides the controls, and another shows them again.
    let back = app.buttons["Back"]
    XCTAssert(back.exists)
    let picture = window.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5))
    picture.click()
    XCTAssert(back.waitForNonExistence(timeout: 5))
    picture.click()
    XCTAssert(back.waitForExistence(timeout: 5))

    app.typeKey("s", modifierFlags: [])
    XCTAssert(app.staticTexts["Screenshot saved"].waitForExistence(timeout: 5))
    app.typeKey("r", modifierFlags: [])
    XCTAssert(
      app.descendants(matching: .any)["Recording indicator"].firstMatch.waitForExistence(
        timeout: 5))

    // Closing the window while recording asks first, and stopping the recording quits.
    window.buttons[XCUIIdentifierCloseWindow].click()
    let quit = app.sheets.buttons["Stop Recording and Quit"]
    XCTAssert(quit.waitForExistence(timeout: 5))
    quit.click()
    XCTAssert(app.wait(for: .notRunning, timeout: 10))
  }

  @MainActor func testStartingWithoutAccessAndQuitting() {
    let app = launch([
      "CAPTIV_AUDIO_INPUTS": "Capture Card",
      "CAPTIV_MICROPHONE_ACCESS": "denied",
    ])

    // Starting without microphone access asks first, and cancelling stays on the setup page.
    let start = app.buttons["Start"]
    XCTAssert(start.waitForExistence(timeout: 5))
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

    // Clicking a recording plays it, which plays and pauses with its button and Space, moves with its slider and the
    // arrow keys, moves its camera by dragging it, and goes back to the recordings.
    app.activate()
    app.staticTexts["Recordings"].firstMatch.click()
    let recording = app.descendants(matching: .any)["2026-12-13-21-04-11-482"].firstMatch
    XCTAssert(recording.waitForExistence(timeout: 5))
    recording.click()
    let play = app.buttons["Play"]
    XCTAssert(play.waitForExistence(timeout: 5))
    play.click()
    XCTAssert(app.buttons["Pause"].waitForExistence(timeout: 5))
    app.typeKey(" ", modifierFlags: [])
    XCTAssert(play.waitForExistence(timeout: 5))
    app.sliders["Position"].adjust(toNormalizedSliderPosition: 0.5)
    let camera = app.descendants(matching: .any)["Camera preview"].firstMatch
    let playerWindow = app.windows.firstMatch
    let unmoved = camera.frame
    let windowFrame = playerWindow.frame
    camera.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click(
      forDuration: 0.2,
      thenDragTo: playerWindow.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.2)))
    XCTAssertLessThan(camera.frame.midX, unmoved.midX)
    XCTAssertEqual(playerWindow.frame, windowFrame)
    app.typeKey(.rightArrow, modifierFlags: [])
    app.typeKey(.leftArrow, modifierFlags: [])
    app.buttons["Back"].click()
    XCTAssert(recording.waitForExistence(timeout: 5))

    // A recording's context menu deletes it after asking, keeping it when cancelled. Its Delete is found by its icon,
    // which is its identifier, since the Edit menu has its own.
    recording.rightClick()
    app.menuItems["trash"].click()
    let deletion = app.sheets.firstMatch
    XCTAssert(deletion.staticTexts["Delete this recording?"].waitForExistence(timeout: 5))
    deletion.buttons["Cancel"].click()
    XCTAssert(deletion.waitForNonExistence(timeout: 5))
    XCTAssert(recording.exists)
    recording.rightClick()
    app.menuItems["trash"].click()
    XCTAssert(deletion.waitForExistence(timeout: 5))
    deletion.buttons["Delete"].click()
    XCTAssert(recording.waitForNonExistence(timeout: 5))

    // Deleting a screenshot from its context menu asks first, keeping it when cancelled.
    app.staticTexts["Screenshots"].firstMatch.click()
    let newest = "2026-12-13-21-05-30-120.png"
    let middle = "2026-12-13-21-02-14-907.png"
    let oldest = "2026-12-12-20-41-52-336.png"
    let thumbnail = app.descendants(matching: .any)[newest].firstMatch
    XCTAssert(thumbnail.waitForExistence(timeout: 5))
    thumbnail.rightClick()
    app.menuItems["trash"].click()
    XCTAssert(deletion.staticTexts["Delete this screenshot?"].waitForExistence(timeout: 5))
    deletion.buttons["Cancel"].click()
    XCTAssert(deletion.waitForNonExistence(timeout: 5))

    // Clicking a screenshot views it, the arrow keys step between them, and deleting it views the next one.
    thumbnail.click()
    let viewed = app.descendants(matching: .any)
    XCTAssert(viewed[newest].firstMatch.waitForExistence(timeout: 5))
    app.typeKey(.rightArrow, modifierFlags: [])
    XCTAssert(viewed[middle].firstMatch.waitForExistence(timeout: 5))
    app.typeKey(.leftArrow, modifierFlags: [])
    XCTAssert(viewed[newest].firstMatch.waitForExistence(timeout: 5))
    app.typeKey(.rightArrow, modifierFlags: [])
    XCTAssert(viewed[middle].firstMatch.waitForExistence(timeout: 5))
    app.buttons["Delete"].firstMatch.click()
    XCTAssert(deletion.waitForExistence(timeout: 5))
    deletion.buttons["Delete"].click()
    XCTAssert(viewed[oldest].firstMatch.waitForExistence(timeout: 5))

    // Going back shows the thumbnails, without the deleted one.
    app.buttons["Back"].click()
    XCTAssert(thumbnail.waitForExistence(timeout: 5))
    XCTAssertFalse(viewed[middle].firstMatch.exists)

    // Closing the window while not recording quits at once.
    app.windows.firstMatch.buttons[XCUIIdentifierCloseWindow].click()
    XCTAssert(app.wait(for: .notRunning, timeout: 10))
  }
}
