// Simulator tests: taps through the app the way Willy uses it.
// The sign-in and the helper are stood in for by MockServer (made-up golfers);
// the helper's own figures are tested in The Marker repository (console.test.mjs).
import XCTest

final class ConsoleUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String] = [], reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-mock"] + (reset ? ["-uitest-reset"] : []) + extra
        app.launch()
        return app
    }

    private func signIn(_ app: XCUIApplication, password: String) {
        let email = app.textFields["email"]
        XCTAssertTrue(email.waitForExistence(timeout: 15), "The sign-in screen should show first")
        email.tap()
        email.typeText("owner@example.com")
        let pw = app.secureTextFields["password"]
        pw.tap()
        pw.typeText(password)
        app.buttons["signin"].tap()
    }

    private func text(_ app: XCUIApplication, _ s: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
    }

    func test1_WrongPasswordIsRefusedWithAPlainMessage() {
        let app = launch()
        signIn(app, password: "wrong")
        XCTAssertTrue(text(app, "Wrong email or password.").waitForExistence(timeout: 10), "A wrong password should say so plainly")
        XCTAssertTrue(app.buttons["signin"].exists, "It should stay on the sign-in screen")
    }

    func test2_OwnerSeesEverySectionAndEachDetailScreen() {
        let app = launch()
        signIn(app, password: "right-password")

        // First screen: every section filled in
        XCTAssertTrue(text(app, "Public group members").waitForExistence(timeout: 15), "The Scorecard section should show")
        let members = app.descendants(matching: .any)["public-members"]
        XCTAssertTrue(members.exists && members.label.contains("3"), "The Public group should show 3 members")
        XCTAssertTrue(text(app, "Paid hours this month").waitForExistence(timeout: 10), "Google Cloud section should show")
        XCTAssertTrue(text(app, "5.00 of about 50").exists, "All projects' paid hours should add up to 5.00")
        XCTAssertTrue(text(app, "FIDUNIO: Functions used 2.00 paid hours").exists, "The warning should show with its project name")

        // Google Cloud -> FIDUNIO
        app.buttons["open-cloud"].tap()
        XCTAssertTrue(app.buttons["project-fidunio-fef13"].waitForExistence(timeout: 10), "Each project should be listed")
        app.buttons["project-fidunio-fef13"].tap()
        XCTAssertTrue(text(app, "helpalertsweepv1").waitForExistence(timeout: 10), "The project's functions should show")
        XCTAssertTrue(text(app, "45,000").exists, "Today's database reads should show")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Last seen
        XCTAssertTrue(app.buttons["open-lastseen"].waitForExistence(timeout: 10))
        app.buttons["open-lastseen"].tap()
        XCTAssertTrue(text(app, "Test Golfer One").waitForExistence(timeout: 10), "The last-seen list should show golfer names")
        XCTAssertTrue(text(app, "Not seen yet").exists, "A golfer never seen should say Not seen yet")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Downloads
        app.buttons["open-downloads"].tap()
        XCTAssertTrue(text(app, "The Marker").waitForExistence(timeout: 10), "Each app's clicks should show")
        XCTAssertTrue(text(app, "1,240").exists, "All-time clicks should show")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // The Marker
        app.swipeUp()
        app.buttons["open-marker"].tap()
        XCTAssertTrue(text(app, "Test Golf Club").waitForExistence(timeout: 10), "Today's golf course should show")
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    func test3_SignInIsKeptAndSignOutAsksFirst() {
        var app = launch()
        signIn(app, password: "right-password")
        XCTAssertTrue(text(app, "Public group members").waitForExistence(timeout: 15))
        app.terminate()

        // Opening the app again: still signed in
        app = launch(reset: false)
        XCTAssertTrue(text(app, "Public group members").waitForExistence(timeout: 15), "The sign-in should be kept")

        // Sign out asks first; Cancel keeps you in
        app.swipeUp(); app.swipeUp()
        app.buttons["signout"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5), "Sign out should ask first")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["signout"].exists, "Cancel should keep you signed in")
        app.buttons["signout"].tap()
        let inSheet = app.sheets.buttons["Sign out"]
        if inSheet.waitForExistence(timeout: 5) { inSheet.tap() }
        else { app.buttons.matching(NSPredicate(format: "label == 'Sign out'")).allElementsBoundByIndex.last?.tap() }
        XCTAssertTrue(app.textFields["email"].waitForExistence(timeout: 10), "After signing out, the sign-in screen should show")
    }

    func test4_AnAccountThatIsNotTheOwnerIsTurnedAway() {
        let app = launch(["-mock-not-owner"])
        signIn(app, password: "right-password")
        XCTAssertTrue(text(app, "not the app owner").waitForExistence(timeout: 15), "A non-owner should be told and signed out")
        XCTAssertTrue(app.textFields["email"].exists, "It should be back on the sign-in screen")
    }
}
