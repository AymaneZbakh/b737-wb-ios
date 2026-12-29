import XCTest

/// The iPad on its side: inputs, today's maximums and the envelope next to each other.
final class OnPadTests: XCTestCase {
    /// Apple's own keys: the first one replaces the old number, tapping a row's name opens its number too, and only numbers go in.
    func testTypingReplacesTheNumber() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        func open(_ name: String) { app.textFields[name].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        func check(_ name: String, shows value: String) {
            let shows = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: app.textFields[name])
            XCTAssertEqual(XCTWaiter().wait(for: [shows], timeout: 10), .completed, "\(name) shows \(app.textFields[name].value ?? "nothing"), not \(value)")
        }
        app.launchArguments = ["-demo", "ok", "-appearance", "dark"]
        app.launch()
        XCTAssertTrue(app.textFields["Payload"].waitForExistence(timeout: 30))
        open("Payload")
        app.typeText("22300")
        check("Payload", shows: "22300")
        open("DOI")
        check("Payload", shows: "22,300")
        app.typeText("48.25")
        check("DOI", shows: "48.25")
        app.staticTexts["Trip fuel"].firstMatch.tap()
        app.typeText(XCUIKeyboardKey.delete.rawValue + "5$0a00")
        check("Trip fuel", shows: "5000")
        check("DOI", shows: "48.25")
        // The same number again, right after it was typed.
        open("Trip fuel")
        app.typeText("4100")
        check("Trip fuel", shows: "4100")
        XCTAssertTrue(app.keyboards.count > 0, "Apple's keyboard is not open")
    }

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
