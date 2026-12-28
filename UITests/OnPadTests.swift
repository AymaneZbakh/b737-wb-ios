import XCTest

/// The iPad on its side: inputs, today's maximums and the envelope next to each other.
final class OnPadTests: XCTestCase {
    func testLandscape() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func keepPicture(_ name: String) {
            sleep(1)
            let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            picture.name = name
            picture.lifetime = .keepAlways
            add(picture)
        }
        XCUIDevice.shared.orientation = .landscapeLeft
        for (demo, look) in [("ok", "light"), ("over", "dark")] {
            app.launchArguments = ["-demo", demo, "-appearance", look]
            app.launch()
            XCTAssertTrue(app.textFields["Payload"].waitForExistence(timeout: 30))
            for title in ["Today", "Envelope", "Details"] { XCTAssertTrue(app.staticTexts[title].firstMatch.exists, title) }
            keepPicture("pad landscape " + demo)
            app.staticTexts["Extra crew"].firstMatch.swipeUp(velocity: .slow)
            app.staticTexts["Details"].firstMatch.swipeUp(velocity: .slow)
            keepPicture("pad scrolled " + demo)
        }
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Reset to defaults"].waitForExistence(timeout: 10))
        keepPicture("pad settings")
    }
}
