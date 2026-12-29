import XCTest

/// Experiment only: one clean launch per way of opening a number, then the same number again after closing.
final class OnPadTests: XCTestCase {
    func testProbe() {
        continueAfterFailure = true
        let app = XCUIApplication()
        let ways: [(name: String, args: [String], spot: String)] = [
            ("app number", [], "number"), ("app title", [], "title"), ("app by code", ["-auto", "1"], "none"), ("app all off", ["-off", "7"], "number"),
            ("plain swiftui", ["-scene", "swiftui"], "number"), ("plain uikit", ["-scene", "uikit"], "number"), ("plain uikit true", ["-scene", "uikitTrue"], "number"),
        ]
        for way in ways {
            app.launchArguments = ["-demo", "ok", "-appearance", "light"] + way.args
            app.launch()
            let plain = way.args.contains("-scene")
            let field = plain ? app.textFields.firstMatch : app.textFields["Payload"]
            XCTAssertTrue(field.waitForExistence(timeout: 40))
            let f = field.frame, blank = app.staticTexts[plain ? "Blank" : "Weight"].firstMatch.frame
            func tap(_ what: String, _ x: CGFloat, _ y: CGFloat) {
                print(String(format: "MARK %.3f ", Date().timeIntervalSince1970) + way.name + ": " + what)
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)).tap()
                sleep(3)
            }
            switch way.spot {
            case "number": tap("tap number", f.midX, f.midY)
            case "title": tap("tap title", f.minX - 150, f.midY)
            default: print(String(format: "MARK %.3f ", Date().timeIntervalSince1970) + way.name + ": wait"); sleep(9)
            }
            tap("tap blank", blank.midX, blank.midY)
            tap("tap number again", f.midX, f.midY)
        }
    }
}
