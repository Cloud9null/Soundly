import XCTest

@MainActor
final class NavigationTests: XCTestCase {
    func testOfflineNavigationAndNowPlaying() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout: 10))
        capture(app,"Home")
        app.tabBars.buttons["Library"].tap()
        XCTAssertTrue(app.navigationBars["Library"].exists)
        XCTAssertTrue(app.buttons["libraryPlaylists"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["libraryCategory-Songs"].exists)
        capture(app,"Library")
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.descendants(matching:.any)["themePicker"].exists)
        capture(app,"Settings")
        XCTAssertTrue(app.buttons["miniPlayerOpen"].waitForExistence(timeout:5))
        app.buttons["miniPlayerOpen"].tap()
        XCTAssertTrue(app.staticTexts["Nothing playing"].waitForExistence(timeout: 3))
        capture(app,"Now Playing — empty library")
        app.buttons["nowPlayingDone"].tap()
        XCTAssertTrue(app.buttons["nowPlayingDone"].waitForNonExistence(timeout:5),"Dismiss must uncover Settings")
        let signalPath = app.buttons["settingsSignalPath"]
        for _ in 0..<3 {
            if signalPath.isHittable { break }
            app.collectionViews.firstMatch.swipeUp()
        }
        // A native Form can remain in deceleration after swipeUp reports idle.
        // Wait for a visible, stationary row before sending the navigation tap.
        var previousFrame:CGRect?
        let stationary = NSPredicate { _,_ in
            let frame = signalPath.frame
            defer { previousFrame = frame }
            guard signalPath.isHittable,let previousFrame else { return false }
            // Native glass/AX transforms can vary by a fraction of a point while stationary.
            return abs(previousFrame.minX-frame.minX) < 0.5 && abs(previousFrame.minY-frame.minY) < 0.5
                && abs(previousFrame.width-frame.width) < 0.5 && abs(previousFrame.height-frame.height) < 0.5
        }
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:stationary,object:signalPath)],timeout:20),.completed)
        signalPath.tap()
        XCTAssertTrue(app.navigationBars["Signal Path"].waitForExistence(timeout:10))
        XCTAssertTrue(app.descendants(matching:.any)["signalPathStatus"].exists)
        capture(app,"Signal Path — inactive session")
    }
    func testPrimaryControlLabelsAndTouchTarget() throws {
        let app = XCUIApplication(); app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout:10))
        let player = app.buttons["miniPlayerOpen"]
        XCTAssertTrue(player.waitForExistence(timeout:5))
        XCTAssertFalse(player.label.isEmpty)
        XCTAssertEqual(player.value as? String,"No track selected")
        XCTAssertGreaterThanOrEqual(player.frame.height,44)
        XCTAssertGreaterThanOrEqual(player.frame.width,44)
        try app.performAccessibilityAudit(for:.sufficientElementDescription)
    }
    func testEmptySearchMessageUsesActualQuery() {
        let app = XCUIApplication(); app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout:10))
        app.tabBars.buttons["Library"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout:5))
        let query = "soundly-reference-no-match"
        search.tap(); search.typeText(query)
        let message = app.staticTexts.containing(NSPredicate(format:"label CONTAINS[c] %@ AND label CONTAINS %@","No Results",query)).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout:5))
        XCTAssertFalse(app.staticTexts["Your library is empty"].exists)
        capture(app,"Library — unmatched local search")
    }
    private func capture(_ app:XCUIApplication,_ name:String) {
        let attachment = XCTAttachment(screenshot:app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}

extension NavigationTests {
    func testThemeSelectionAndRelaunch() {
        let app = XCUIApplication()
        func openThemes() {
            app.launch()
            let settings = app.tabBars.buttons["Settings"]
            XCTAssertTrue(settings.waitForExistence(timeout: 10))
            settings.tap()
            app.descendants(matching: .any)["themePicker"].firstMatch.tap()
        }
        func assertActive(_ name: String) {
            let current = app.descendants(matching: .any)["activeThemeName"].firstMatch
            XCTAssertTrue(current.wait(for: \.label, toEqual: name, timeout: 5))
        }
        openThemes()
        app.segmentedControls.buttons["Presets"].tap()
        app.buttons["pair-Studio"].tap()
        app.segmentedControls.buttons["Night"].tap()
        assertActive("Ink")
        app.buttons["pair-Coast"].tap()
        assertActive("Ocean")
        capture(app, "Presets night")
        app.segmentedControls.buttons["Day"].tap()
        assertActive("Seafoam")
        capture(app, "Presets day")
        app.terminate()
        openThemes()
        assertActive("Seafoam")
        app.segmentedControls.buttons["Auto"].tap()
        app.segmentedControls.buttons["Single"].tap()
        app.buttons["theme-light"].tap()
        assertActive("Light")
        app.buttons["theme-system"].tap()
        assertActive("System")
    }
}
