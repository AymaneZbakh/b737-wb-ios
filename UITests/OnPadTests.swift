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
            let crew = app.staticTexts["Extra crew"].firstMatch, before = crew.frame.minY
            for column in [0.2, 0.55] {
                app.coordinate(withNormalizedOffset: CGVector(dx: column, dy: 0.8))
                    .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: column, dy: 0.45)))
            }
            XCTAssertLessThan(crew.frame.minY, before, "The inputs did not scroll")
            keepPicture("pad scrolled " + demo)
        }
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Reset to defaults"].waitForExistence(timeout: 10))
        keepPicture("pad settings")
    }
}
