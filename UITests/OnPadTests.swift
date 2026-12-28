import XCTest

/// Experiment only: taps numbers on the iPad with parts of the app's own focus handling switched off.
final class OnPadTests: XCTestCase {
    func testProbe() {
        continueAfterFailure = true
        let app = XCUIApplication()
        for off in [0, 1, 2, 4, 7] {
            app.launchArguments = ["-demo", "ok", "-appearance", "light", "-off", "\(off)"]
            app.launch()
            XCTAssertTrue(app.textFields["Payload"].waitForExistence(timeout: 40))
            sleep(2)
            let payload = app.textFields["Payload"].frame, fuel = app.textFields["Takeoff fuel"].frame, blank = app.staticTexts["Weight"].firstMatch.frame
            func tap(_ what: String, _ x: CGFloat, _ y: CGFloat) {
                let spot = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
                print(String(format: "MARK %.3f off=%d ", Date().timeIntervalSince1970, off) + what)
                spot.tap()
                sleep(3)
            }
            tap("A payload number", payload.midX, payload.midY)
            tap("B fuel number while open", fuel.midX, fuel.midY)
            tap("C fuel number", fuel.midX, fuel.midY)
            tap("D blank", blank.midX, blank.midY)
            tap("E payload title", payload.minX - 150, payload.midY)
            tap("F blank", blank.midX, blank.midY)
            tap("G payload number again", payload.midX, payload.midY)
        }
    }
}
