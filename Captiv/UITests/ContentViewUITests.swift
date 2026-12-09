import XCTest

nonisolated final class ContentViewUITests: XCTestCase {
  @MainActor func testShowsNoCaptureDevice() {
    let app = XCUIApplication()
    app.launch()

    XCTAssert(app.staticTexts["No capture device connected."].exists)
  }
}
