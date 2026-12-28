import XCTest

/// Uses the app as a person would: type a payload, read the result, close and reopen, reset, undo.
final class UsingTheAppTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func anything(saying words: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
    }

    private func keepPicture(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func wait(for field: XCUIElement, toShow value: String) {
        let shows = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: field)
        XCTAssertEqual(XCTWaiter.wait(for: [shows], timeout: 10), .completed, "\(field) shows \(field.value ?? "nothing"), not \(value)")
    }

    func testTypeReadReopenResetUndo() {
        app.launchArguments = ["-demo", "ok", "-appearance", "light"]
        app.launch()
        let payload = app.textFields["Payload"], index = app.textFields["DOI"]
        XCTAssertTrue(payload.waitForExistence(timeout: 30))
        XCTAssertTrue(anything(saying: "Within limits").exists)

        // Typing replaces the old number, and the result follows at once.
        index.tap()
        index.typeText("48.25")
        wait(for: index, toShow: "48.25")
        app.buttons["Done"].tap()
        payload.tap()
        payload.typeText("22300")
        wait(for: payload, toShow: "22300")
        XCTAssertTrue(anything(saying: "Landing 1,451 kg over MLW").waitForExistence(timeout: 10))
        sleep(1)
        keepPicture("typing")
        app.buttons["Done"].tap()
        wait(for: payload, toShow: "22,300")

        app.tabBars.buttons["Result"].tap()
        XCTAssertTrue(anything(saying: "Over today's limit by").waitForExistence(timeout: 10))
        app.swipeUp()
        keepPicture("result middle")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Landing, '")).firstMatch.tap()
        XCTAssertTrue(anything(saying: "Landing index").waitForExistence(timeout: 10))
        sleep(1)
        XCTAssertTrue(anything(saying: "1,451 kg over 72,349 today").exists)
        keepPicture("envelope landing")
        app.swipeUp()
        keepPicture("result lower half")

        // The flight is still there after closing the app.
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(payload.waitForExistence(timeout: 30))
        wait(for: payload, toShow: "22,300")
        wait(for: index, toShow: "48.25")

        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Reset to defaults"].waitForExistence(timeout: 10))
        XCTAssertTrue(anything(saying: "by Aymane ZBAKH").exists)
        XCTAssertFalse(anything(saying: "Royal Air Maroc").exists)
        app.buttons["Dark"].tap()
        sleep(1)
        keepPicture("settings dark")
        app.buttons["Automatic"].tap()
        sleep(1)
        keepPicture("settings")
        app.buttons["Reset to defaults"].tap()
        wait(for: payload, toShow: "15,000")
        app.buttons["Undo"].tap()
        wait(for: payload, toShow: "22,300")
        app.swipeUp()
        app.swipeUp()
        keepPicture("inputs lower half")

        app.terminate()
        app.launchArguments = ["-demo", "ok", "-appearance", "dark"]
        app.launch()
        XCTAssertTrue(payload.waitForExistence(timeout: 30))
        app.swipeUp(velocity: .slow)
        sleep(1)
        keepPicture("dark inputs scrolled")
        app.tabBars.buttons["Result"].tap()
        XCTAssertTrue(anything(saying: "Max takeoff weight today").waitForExistence(timeout: 10))
        app.swipeUp(velocity: .slow)
        sleep(1)
        keepPicture("dark result scrolled")
        app.terminate()
        app.launchArguments = ["-demo", "over", "-appearance", "light"]
        app.launch()
        XCTAssertTrue(payload.waitForExistence(timeout: 30))

        XCUIDevice.shared.orientation = .landscapeLeft
        app.tabBars.buttons["Result"].tap()
        XCTAssertTrue(anything(saying: "Over today's limit by").waitForExistence(timeout: 10))
        keepPicture("landscape")
        XCUIDevice.shared.orientation = .portrait
    }
}
