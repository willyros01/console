// Simulator tests: taps through the app the way Willy uses it.
// The sign-in and the helper are stood in for by MockServer (made-up golfers);
// the helper's own figures are tested in The Marker repository (console.test.mjs).
import XCTest

final class ConsoleUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false; Self.closeApp() }

    // Close the app at the end of every test and wait until it has really gone,
    // so the next test never has to close a copy that is still shutting down
    // (the simulator then sometimes gives up: "Failed to terminate", 4 Dec 2026).
    override func tearDown() { Self.closeApp() }

    private static func closeApp() {
        let app = XCUIApplication()
        if app.state != .notRunning {
            app.terminate()
            _ = app.wait(for: .notRunning, timeout: 30)
        }
    }

    private func launch(_ extra: [String] = [], reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-mock"] + (reset ? ["-uitest-reset"] : []) + extra
        app.launchEnvironment["TZ"] = "America/Toronto"   // Willy's clock: dates must not shift a day
        app.launch()
        return app
    }

    private func signIn(_ app: XCUIApplication, password: String) {
        step("Signing in as the owner")
        let email = app.textFields["email"]
        XCTAssertTrue(email.waitForExistence(timeout: 15), "The sign-in screen should show first")
        type(app, email, "owner@example.com")
        type(app, app.secureTextFields["password"], password)
        app.buttons["signin"].tap()
    }

    /// Tap a field until the keyboard is really up, then type (a single tap
    /// sometimes leaves the field without focus in the simulator).
    private func type(_ app: XCUIApplication, _ field: XCUIElement, _ text: String) {
        #if targetEnvironment(macCatalyst)
        field.tap(); field.typeText(text); return   // the Mac has a real keyboard
        #endif
        var focused = false
        for _ in 0..<5 {
            field.tap()
            if app.keyboards.firstMatch.waitForExistence(timeout: 3) { focused = true; break }
        }
        XCTAssertTrue(focused, "The keyboard should come up when a field is tapped")
        field.typeText(text)
    }

    /// A plain-words progress line in the run's log while the test runs (Willy, 5 Dec 2026).
    private func step(_ what: String) {
        // Written straight away (not held back), so it shows even if the next action fails
        FileHandle.standardError.write(Data(("STEP: " + what + "\n").utf8))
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

    /// Scrolls the first screen until the element can be tapped (iPhone: one card under the other).
    /// (Unchanged since 4 Dec 2026: used for rows, buttons and texts, which are all short.)
    private func reach(_ app: XCUIApplication, _ el: XCUIElement) {
        var tries = 0
        while !(el.exists && el.isHittable) && tries < 8 { app.swipeUp(); tries += 1 }
        if tries > 0 { sleep(1) }   // let the scrolling stop: a tap on a moving list only stops it
        XCTAssertTrue(el.isHittable, "\(el) should be on screen")
    }

    /// For a CARD, which can be taller than the iPhone's free space (27 Dec 2026: the Cloudflare card grew):
    /// scroll in short slow drags that do not fling the list, until the card's TOP is on screen.
    private func topOnScreen(_ app: XCUIApplication, _ el: XCUIElement) -> Bool {
        guard el.exists else { return false }
        let win = app.windows.firstMatch.frame, f = el.frame
        return f.minY >= win.minY + 100 && f.minY + 60 <= win.maxY - 40
    }
    private func reachTop(_ app: XCUIApplication, _ el: XCUIElement) {
        var tries = 0
        while !topOnScreen(app, el) && tries < 16 {
            if el.exists {
                let up = el.frame.minY > app.windows.firstMatch.frame.midY   // below the middle: bring it up
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.7 : 0.3))
                let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.4 : 0.6))
                from.press(forDuration: 0.1, thenDragTo: to)
            } else { app.swipeUp() }
            tries += 1
        }
        if tries > 0 { sleep(1) }
        XCTAssertTrue(topOnScreen(app, el), "\(el) should be on screen")
    }

    /// Opens a card's screen the way Willy does: scroll to it, tap near its top (its title), and check the
    /// screen really opened (its title at the top). If the first tap only stopped the scrolling,
    /// tap once more, as a person would (4 Dec 2026).
    private func open(_ app: XCUIApplication, _ el: XCUIElement, _ title: String) {
        reachTop(app, el)
        let spot = el.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 30))
        spot.tap()
        let bar = app.navigationBars[title]
        if !bar.waitForExistence(timeout: 5), el.exists { spot.tap() }
        XCTAssertTrue(bar.waitForExistence(timeout: 10), "The \(title) screen should open")
    }

    private func back(_ app: XCUIApplication) { app.navigationBars.buttons.element(boundBy: 0).tap() }

    private func top(_ app: XCUIApplication) { for _ in 0..<4 { app.swipeDown() } }

    func test2_OwnerSeesEverySectionAndEachDetailScreen() {
        let app = launch()
        signIn(app, password: "right-password")

        // First screen: a card per area, each with its figures
        let scorecard = app.buttons["open-lastseen"]
        XCTAssertTrue(scorecard.waitForExistence(timeout: 20), "The Scorecard card should show")
        XCTAssertTrue(scorecard.label.contains("Public group members") && scorecard.label.contains("3"), "The Public group should show 3 members")
        let cloud = app.buttons["open-cloud"]
        XCTAssertTrue(cloud.waitForExistence(timeout: 10), "The Google Cloud card should show")
        XCTAssertTrue(cloud.label.contains("5.00 h"), "All projects' paid hours should add up to 5.00")
        XCTAssertTrue(text(app, "FIDUNIO: Functions used 2.00 paid hours").exists, "The warning should show with its project name")

        // Google Cloud -> FIDUNIO
        open(app, cloud, "Google Cloud")
        // The graph and the day-by-day table sit above the project list: on a smaller iPhone
        // the list starts below the screen, so scroll down to it (4 Dec 2026, iOS 26 simulator)
        sleep(1); reach(app, app.buttons["project-fidunio-fef13"])
        XCTAssertTrue(app.buttons["project-fidunio-fef13"].exists, "Each project should be listed")
        app.buttons["project-fidunio-fef13"].tap()
        XCTAssertTrue(text(app, "helpalertsweepv1").waitForExistence(timeout: 10), "The project's functions should show")
        XCTAssertTrue(text(app, "45,000").exists, "Today's database reads should show")
        back(app); back(app)

        // App Store -> all apps -> Fairpot -> countries
        let store = app.buttons["open-appstore"]
        XCTAssertTrue(store.waitForExistence(timeout: 10), "The App Store card should show")
        XCTAssertTrue(store.label.contains("37"), "The App Store card should show 37 downloads in 30 days")
        open(app, store, "App Store")
        // 1.1.3: the day-by-day table now sits above the app list, so scroll down to it
        sleep(1); reach(app, app.buttons["app-111"])
        XCTAssertTrue(app.buttons["app-111"].exists, "Each app should be listed")
        app.buttons["app-111"].tap()
        XCTAssertTrue(text(app, "Canada").waitForExistence(timeout: 10), "Downloads by country should show")
        XCTAssertFalse(text(app, "United States").exists, "The US had no downloads in the last 30 days")
        app.segmentedControls["country-period"].buttons["12 months"].tap()
        XCTAssertTrue(text(app, "United States").waitForExistence(timeout: 5), "12 months should add the United States")
        back(app); back(app)

        // Last seen
        top(app)
        open(app, scorecard, "The Scorecard")
        XCTAssertTrue(text(app, "Test Golfer One").waitForExistence(timeout: 10), "The last-seen list should show golfer names")
        XCTAssertTrue(text(app, "Not seen yet").exists, "A golfer never seen should say Not seen yet")
        back(app)

        // Download clicks
        let clicks = app.buttons["open-downloads"]
        open(app, clicks, "Download clicks")
        XCTAssertTrue(text(app, "1,240").waitForExistence(timeout: 10), "All-time clicks should show")
        back(app)

        // The Marker
        let marker = app.buttons["open-marker"]
        open(app, marker, "The Marker")
        XCTAssertTrue(text(app, "Test Golf Club").waitForExistence(timeout: 10), "Today's golf course should show")
        back(app)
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
        reach(app, app.buttons["signout"])
        app.buttons["signout"].tap()
        let ask = app.alerts["Sign out of Console?"]
        XCTAssertTrue(ask.waitForExistence(timeout: 5), "Sign out should ask first")
        ask.buttons["Cancel"].tap()
        XCTAssertTrue(app.buttons["signout"].waitForExistence(timeout: 5), "Cancel should keep you signed in")
        app.buttons["signout"].tap()
        XCTAssertTrue(ask.waitForExistence(timeout: 5), "Sign out should ask again")
        ask.buttons["Sign out"].tap()
        XCTAssertTrue(app.textFields["email"].waitForExistence(timeout: 10), "After signing out, the sign-in screen should show")
    }

    func test4_AnAccountThatIsNotTheOwnerIsTurnedAway() {
        let app = launch(["-mock-not-owner"])
        signIn(app, password: "right-password")
        XCTAssertTrue(text(app, "not the app owner").waitForExistence(timeout: 15), "A non-owner should be told and signed out")
        XCTAssertTrue(app.textFields["email"].exists, "It should be back on the sign-in screen")
    }

    func test5_PullingDownUpdatesEveryCardWithoutErrors() {
        let app = launch()
        signIn(app, password: "right-password")
        let scorecard = app.buttons["open-lastseen"]
        XCTAssertTrue(scorecard.waitForExistence(timeout: 20), "The first load should fill the cards")

        // Pull down from the top of the screen, twice, as Willy does
        for round in 1...2 {
            let list = app.scrollViews.firstMatch
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15))
                .press(forDuration: 0.1, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)))
            sleep(1)
            let busy = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: text(app, "Updating"))
            XCTAssertEqual(XCTWaiter.wait(for: [busy], timeout: 20), .completed, "Pull-down \(round) should finish updating")
            XCTAssertFalse(text(app, "No connection").exists, "Pull-down \(round) must not show No connection")
            XCTAssertFalse(text(app, "Stopped before").exists, "Pull-down \(round) must not stop half-way")
            XCTAssertTrue(scorecard.exists && scorecard.label.contains("3"), "After pull-down \(round) the figures should still show")
        }
    }

    func test6_TheTextSizeButtonGoesAThroughAPlusPlusAndBack() {
        let app = launch()
        signIn(app, password: "right-password")
        let size = app.buttons["text-size"]
        XCTAssertTrue(size.waitForExistence(timeout: 20), "The text size button should be at the top right")
        XCTAssertTrue(size.label.hasSuffix("A+"), "It should start at A+, like The Scorecard")
        size.tap()
        XCTAssertTrue(app.buttons["text-size"].label.hasSuffix("A++"), "One tap: A++")
        app.buttons["text-size"].tap()
        XCTAssertTrue(app.buttons["text-size"].label.hasSuffix(" A"), "Two taps: A")
        app.buttons["text-size"].tap()
        XCTAssertTrue(app.buttons["text-size"].label.hasSuffix("A+"), "Three taps: back to A+")
        XCTAssertTrue(app.buttons["open-lastseen"].exists, "The cards stay on screen while the size changes")
    }

    func test7_DayByDayTablesWithTotalsAndTheRightDates() {
        let app = launch()
        signIn(app, password: "right-password")
        let cloud = app.buttons["open-cloud"]
        XCTAssertTrue(cloud.waitForExistence(timeout: 20), "The Google Cloud card should show")
        open(app, cloud, "Google Cloud")

        // Google Cloud: Day | FIDUNIO | Sco | Total, with the month row
        let month = text(app, "Month")
        reach(app, month)
        let screen = app.collectionViews.firstMatch   // this screen only, not the first screen behind it
        let has = { (s: String) in screen.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch.exists }
        XCTAssertTrue(has("Dec 1"), "Dec 1's hours should be on Dec 1")
        XCTAssertFalse(has("Nov 30"), "Nothing should move to Nov 30 (the one-day shift)")
        XCTAssertTrue(text(app, "Dec 3 (so far)").exists, "Today should say so far")
        XCTAssertTrue(text(app, "4.50").exists, "FIDUNIO's month total should be 4.50")
        XCTAssertTrue(text(app, "5.00").exists, "All projects' month total should be 5.00")
        XCTAssertTrue(text(app, "Sco = The Scorecard").exists, "A shortened column title should be explained")
        back(app)

        // App Store: Day | Fairpot | Marker | Total, with the 30-day row
        top(app)
        let store = app.buttons["open-appstore"]
        open(app, store, "App Store")
        let days30 = app.staticTexts.matching(NSPredicate(format: "label == '30 days'")).firstMatch
        reach(app, days30)
        XCTAssertTrue(text(app, "Marker").exists, "Each app with downloads should have a column")
        XCTAssertTrue(text(app, "35").exists, "Fairpot's 30-day total should be 35")
        XCTAssertTrue(text(app, "37").exists, "All apps' 30-day total should be 37")
    }

    func test8_CloudflareCardShowsTodayAndEachHelperWithTheMonthTotal() {
        let app = launch()
        signIn(app, password: "right-password")
        let cf = app.buttons["open-cloudflare"]
        XCTAssertTrue(cf.waitForExistence(timeout: 20), "The Cloudflare card should show")
        XCTAssertTrue(text(app, "Requests today").exists, "The card should show today's requests")
        XCTAssertTrue(text(app, "Scorecard scans today").exists, "The card should show today's scans")
        open(app, cf, "Cloudflare")

        XCTAssertTrue(text(app, "The Marker").waitForExistence(timeout: 10), "The Marker helper should be listed")
        XCTAssertTrue(text(app, "Wire").exists, "The Wire helper should be listed")
        let month = text(app, "Month")
        reach(app, month)
        XCTAssertTrue(month.exists, "The day-by-day table should end with a Month row")
        XCTAssertTrue(text(app, "Dec 4 (so far)").exists, "Today should say so far")
        XCTAssertTrue(text(app, "6,460").exists, "The month's AI total should be 6,460 neurons")
    }

    func test11_CloudflareCardShowsTheFidunioCallRelayAgainstTheStop() {
        let app = launch()
        signIn(app, password: "right-password")
        let cf = app.buttons["open-cloudflare"]
        XCTAssertTrue(cf.waitForExistence(timeout: 20), "The Cloudflare card should show")
        XCTAssertTrue(text(app, "Call relay, last 31 days: 6.50 GB").exists, "The card should show the relay's use over 31 days")
        XCTAssertTrue(text(app, "Stops at 900 GB · 1,000 GB free a month").exists, "The card should show the stop and the free amount")
        XCTAssertTrue(text(app, "This month: 0.50 GB · today: 0.50 GB").exists, "The card should show this month and today")
        open(app, cf, "Cloudflare")

        let title = text(app, "FIDUNIO call relay")
        reach(app, title)
        XCTAssertTrue(title.exists, "The Cloudflare page should have a call relay section")
        let day = text(app, "Nov 20")
        reach(app, day)
        XCTAssertTrue(day.exists, "Each day with relay use should be listed")
        XCTAssertTrue(text(app, "6.00 GB").exists, "Nov 20's total should be 6.00 GB")
    }

    func test9_ScheduledJobsCardNamesAFailingJobAndHelperNotesShow() {
        let app = launch()
        signIn(app, password: "right-password")
        let jobs = app.buttons["open-cronjobs"]
        XCTAssertTrue(jobs.waitForExistence(timeout: 20), "The Scheduled jobs card should show")
        reach(app, jobs)
        XCTAssertTrue(text(app, "Jobs switched on").exists, "The card should count the jobs switched on")
        XCTAssertTrue(text(app, "Failing now").exists, "The card should count the failing jobs")
        XCTAssertTrue(text(app, "Scorecard nightly backup").exists, "A failing job should be named on the card")
        XCTAssertTrue(text(app, "Read from cron-job.org at 11:05 am").exists, "The helper's note should show under the card")
        open(app, jobs, "Scheduled jobs")

        XCTAssertTrue(text(app, "Wire news").waitForExistence(timeout: 10), "Every job should be listed")
        XCTAssertTrue(text(app, "Failed: took too long").exists, "A failure should be said in plain words")
        XCTAssertTrue(text(app, "Switched off").exists, "A job that is off should say so")
        XCTAssertTrue(text(app, "Next run").exists, "Each job that is on should say when it runs next")
        back(app)

        top(app)
        let note = text(app, "Apple last checked 10:52 am")
        reach(app, note)
        XCTAssertTrue(note.exists, "The App Store card should show the helper's note")
    }

    func test10_AppLauncherOpensAppsByIDWithTheAddressAsBackupAndCanBeHidden() {
        let app = launch()
        signIn(app, password: "right-password")
        let row = app.descendants(matching: .any)["launcher"]
        if !row.waitForExistence(timeout: 20) {
            // Say what is on the screen instead, so a failure can be understood from the log
            let shown = app.staticTexts.allElementsBoundByIndex.prefix(40).map { $0.label }.filter { !$0.isEmpty }
            XCTFail("The app launcher should be at the top. On screen instead: " + shown.joined(separator: " | "))
            return
        }

        step("The app launcher is at the top")
        // An installed app opens by its app ID, for real (Settings here; TextEdit on the Mac)
        step("Opening an installed app by its app ID (" + testAppID + ")")
        app.buttons["launch-Test app"].tap()
        let other = XCUIApplication(bundleIdentifier: testAppID)
        // It opened if that app is now in front, or the Console has gone behind it
        // (on the Mac the test may not see TextEdit itself, but it sees the Console step back).
        let opened = other.wait(for: .runningForeground, timeout: 15) || app.wait(for: .runningBackground, timeout: 5)
        if !opened {
            let refused = text(app, "could not be opened").exists
            XCTFail(refused
                ? "The Console could not open \(testAppID) by its app ID: this device refused it"
                : "Nothing visible opened: \(testAppID) is in state \(other.state.rawValue), the Console in state \(app.state.rawValue)")
            return
        }
        step("It opened; going back to the Console")
        // Not closing the other app (27 Dec 2026: the simulator refused to close its own Settings app,
        // "Failed to terminate com.apple.Preferences"). Bringing the Console back to the front is what a person does.
        app.activate()
        _ = app.wait(for: .runningForeground, timeout: 15)
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Back in the Console")

        // Not installed, with an address: the address is the backup
        step("An app that is not installed falls back to its address")
        app.buttons["launch-Scorecard"].tap()
        XCTAssertTrue(text(app, "Opened: https://www.cuberoot-systems.com/scorecard/join/").waitForExistence(timeout: 5), "Scorecard should fall back to its address")
        // Not installed, no address: said plainly
        step("An app that is not installed and has no address is said plainly")
        app.buttons["launch-Marker"].tap()
        XCTAssertTrue(text(app, "Marker could not be opened from here on this device.").waitForExistence(timeout: 5), "A missing app with no address should be said plainly")
        // A web app opens its address
        step("A web app opens its address")
        app.buttons["launch-Wire"].tap()
        XCTAssertTrue(text(app, "Opened: https://willyros01.github.io/balita/").waitForExistence(timeout: 5), "Wire should open its web app")

        #if !targetEnvironment(macCatalyst)
        step("Hiding the launcher and showing it again")
        let hide = app.descendants(matching: .any)["launcher-hide"]
        XCTAssertTrue(hide.waitForExistence(timeout: 5), "The launcher should have its hide mark")
        hide.tap()
        XCTAssertTrue(app.descendants(matching: .any)["launcher"].waitForNonExistence(timeout: 5), "Hide should remove the launcher")
        let show = app.buttons["launcher-show"]
        reach(app, show)
        show.tap()
        top(app)
        XCTAssertTrue(app.descendants(matching: .any)["launcher"].waitForExistence(timeout: 5), "Show app launcher should bring it back")
        #endif
    }

    private var testAppID: String {
        #if targetEnvironment(macCatalyst)
        return "com.apple.TextEdit"
        #else
        return "com.apple.Preferences"
        #endif
    }
}
