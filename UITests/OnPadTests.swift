import XCTest

/// The iPad: everything on one page, and numbers typed on the app's own pad, never the system keyboard.
final class OnPadTests: XCTestCase {
    func testTypingNeverOpensTheKeyboard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let payload = app.buttons["Payload"], index = app.buttons["DOI"], mlw = app.buttons["MLW"]
        func press(_ keys: String...) { keys.forEach { app.buttons[$0].firstMatch.tap() } }
        func keepPicture(_ name: String) {
            sleep(1)
            let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            picture.name = name
            picture.lifetime = .keepAlways
            add(picture)
        }
        func check(_ field: XCUIElement, shows value: String) {
            let shows = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: field)
            XCTAssertEqual(XCTWaiter.wait(for: [shows], timeout: 10), .completed, "\(field.value ?? "nothing"), not \(value)")
            XCTAssertEqual(app.keyboards.count, 0, "The system keyboard is open")
        }
        app.launchArguments = ["-demo", "ok", "-appearance", "dark"]
        app.launch()
        XCTAssertTrue(payload.waitForExistence(timeout: 30))
        XCTAssertEqual(app.textFields.count, 0)

        let place = payload.frame
        payload.tap()
        press("2", "2", "3", "0", "0")
        check(payload, shows: "22300")
        XCTAssertEqual(payload.frame, place, "The page moved")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Landing 1,451 kg over MLW'")).firstMatch.exists)
        keepPicture("pad typing")

        // Straight on to the next value, without Done.
        index.tap()
        check(payload, shows: "22,300")
        press("4", "8", ".", "2", "5")
        check(index, shows: "48.25")
        keepPicture("pad typing index")
        app.buttons["Done"].tap()
        check(index, shows: "48.25")
        XCTAssertFalse(app.buttons["Done"].exists)

        // The last rows can be reached too.
        mlw.tap()
        press("6", "5", "0", "0", "1", "Delete", "0")
        check(mlw, shows: "65000")
        app.buttons["Done"].tap()
        check(mlw, shows: "65,000")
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
            XCTAssertTrue(app.buttons["Payload"].waitForExistence(timeout: 30))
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
