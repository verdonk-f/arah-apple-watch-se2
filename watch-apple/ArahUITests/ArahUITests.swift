import XCTest

final class ArahUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launch()
    }

    private func tap(_ id: String) {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        if !button.isHittable { app.swipeUp() }
        button.tap()
    }

    private func expectCue(_ label: String) {
        let cue = app.staticTexts["cue"]
        let predicate = NSPredicate(format: "label == %@", label)
        let ready = XCTNSPredicateExpectation(predicate: predicate, object: cue)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 5), .completed)
    }

    func testTurnsAndArrivalWithoutLocationPermission() {
        tap("demo")
        expectCue("Belok kiri")
        XCTAssertTrue(app.staticTexts["120 m"].exists)
        tap("next")
        expectCue("Belok kanan")
        XCTAssertTrue(app.staticTexts["80 m"].exists)
        tap("next")
        expectCue("Menuju tujuan")
        tap("next")
        expectCue("Sudah tiba")
        XCTAssertFalse(app.buttons["next"].exists)
        tap("stop")
        XCTAssertTrue(app.buttons["demo"].waitForExistence(timeout: 5))
    }

    func testStopAndRestart() {
        tap("demo")
        tap("next")
        expectCue("Belok kanan")
        tap("stop")
        tap("demo")
        expectCue("Belok kiri")
    }
}
