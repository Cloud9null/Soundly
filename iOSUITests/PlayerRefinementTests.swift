import XCTest

@MainActor final class PlayerRefinementTests:XCTestCase {
    private func openPlayer(large:Bool = false,light:Bool = false)->XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--soundly-fixtures"] + (large ? ["--soundly-large-type"] : []) + (light ? ["--soundly-light-player"] : [])
        app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout:30))
        capture(app,large ? "Home — enlarged text" : "Home — native bottom accessory")
        app.tabBars.buttons["Library"].tap()
        openSongs(app)
        XCTAssertTrue(app.buttons["libraryPlayAll"].exists)
        XCTAssertTrue(app.buttons["libraryShuffleAll"].exists)
        XCTAssertTrue(app.staticTexts["libraryTrackCount"].waitForExistence(timeout:10))
        XCTAssertEqual(app.staticTexts["libraryTrackCount"].label,"3 songs")
        capture(app,large ? "Songs — enlarged text" : "Songs — numbered library")
        app.staticTexts["Reference 1"].firstMatch.tap()
        XCTAssertTrue(app.buttons["audioQualityButton"].waitForExistence(timeout:10))
        let toggle = app.buttons["transportToggle"]
        if toggle.label == "Pause" { toggle.tap() }
        return app
    }
    func testPopulatedFullscreenPlayerQualityArtworkAndQueue() {
        let app = openPlayer(light:true)
        XCTAssertTrue(app.staticTexts["Track 1 of 3"].exists)
        XCTAssertFalse(app.tabBars.buttons["Library"].isHittable,"Player must cover the root tab bar")
        assertFooter(app)
        capture(app,"Full-screen player — actual PCM24 reference")
        app.buttons["playbackMenu"].tap()
        app.buttons["View full-screen artwork"].tap()
        XCTAssertTrue(app.buttons["closeArtwork"].waitForExistence(timeout:5))
        capture(app,"Immersive reference artwork")
        app.buttons["closeArtwork"].tap()
        app.buttons["audioQualityButton"].tap()
        XCTAssertTrue(app.navigationBars["Signal Path"].waitForExistence(timeout:5))
        XCTAssertTrue(app.descendants(matching:.any)["rateSummary"].exists)
        XCTAssertTrue(app.descendants(matching:.any)["outputSummary"].exists)
        let outputFormat = app.descendants(matching:.any)["outputPCMFormat"]
        if !outputFormat.exists { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(outputFormat.waitForExistence(timeout:5))
        capture(app,"Live quality report — simulator observations")
        app.buttons["closeQuality"].tap()
        app.buttons["openQueue"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["inlineQueue"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["transportToggle"].isHittable)
        XCTAssertTrue(app.staticTexts["Reference 3"].exists)
        capture(app,"Numbered playback queue")
    }
    func testPlayerFooterAtAccessibilityTextSize() {
        let app = openPlayer(large:true)
        XCTAssertGreaterThan(app.staticTexts["Reference 1"].firstMatch.frame.height,35,"Full-screen presentation must inherit the controlled accessibility text size")
        assertFooter(app)
        capture(app,"Player at accessibility2 text size")
    }
    func testSquareArtworkAndEnabledVisualizerStayBelowHeader() {
        let app = XCUIApplication();app.launchArguments = ["--soundly-fixtures","--soundly-visualizer"];app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout:30))
        app.tabBars.buttons["Library"].tap(); openSongs(app); app.staticTexts.containing(NSPredicate(format:"label BEGINSWITH %@","Reference 1")).firstMatch.tap()
        let cover = app.buttons["expandArtwork"]
        XCTAssertTrue(cover.waitForExistence(timeout:10))
        XCTAssertEqual(cover.frame.width,cover.frame.height,accuracy:1)
        XCTAssertGreaterThanOrEqual(cover.frame.width,app.frame.width*0.7,"Artwork should dominate the player at standard text size")
        XCTAssertFalse(app.sliders["System volume"].exists)
        XCTAssertGreaterThanOrEqual(cover.frame.minY,app.buttons["nowPlayingDone"].frame.maxY)
        XCTAssertTrue(app.descendants(matching:.any)["waveformScrubber"].waitForExistence(timeout:30))
        let pause = app.buttons["transportToggle"];if pause.label == "Pause" { pause.tap() }
        assertFooter(app)
        let scrubber = app.descendants(matching:.any)["waveformScrubber"]
        let deck = app.descendants(matching:.any)["playbackDeck"]
        XCTAssertGreaterThanOrEqual(scrubber.frame.minY,deck.frame.minY)
        XCTAssertLessThanOrEqual(scrubber.frame.maxY,deck.frame.maxY)
        scrubber.coordinate(withNormalizedOffset:CGVector(dx:0.2,dy:0.5)).press(forDuration:0.1,thenDragTo:scrubber.coordinate(withNormalizedOffset:CGVector(dx:0.6,dy:0.5)))
        let sought = NSPredicate(format:"value BEGINSWITH %@","0:3")
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:sought,object:scrubber)],timeout:10),.completed)
        capture(app,"Integrated waveform seek rail and glass playback deck")
        app.buttons["playbackMenu"].tap()
        app.buttons["Player appearance"].tap()
        XCTAssertTrue(app.navigationBars["Player appearance"].waitForExistence(timeout:5))
        XCTAssertTrue(app.descendants(matching:.any)["playerLayoutPicker"].exists)
        let backdrop = app.descendants(matching:.any)["playerBackdropPicker"]
        if !backdrop.exists { app.collectionViews.firstMatch.swipeUp() }
        XCTAssertTrue(backdrop.exists)
        capture(app,"Waveform color and player background controls")
    }
    func testDuplicateScanReviewAndRemoval() {
        let app = XCUIApplication(); app.launchArguments = ["--soundly-fixtures","--soundly-duplicates"]; app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout:30))
        app.tabBars.buttons["Settings"].tap()
        app.buttons["manageDuplicates"].tap()
        XCTAssertTrue(app.navigationBars["Duplicates"].waitForExistence(timeout:5))
        app.buttons["scanDuplicates"].tap()
        XCTAssertTrue(app.buttons["removeDuplicates"].waitForExistence(timeout:30))
        capture(app,"Byte-identical duplicate review — test files only")
        app.buttons["removeDuplicates"].tap()
        app.buttons["Remove extra copies"].tap()
        let result = app.staticTexts["duplicateResult"]
        XCTAssertTrue(result.waitForExistence(timeout:30)); XCTAssertTrue(result.label.contains("Removed 1"))
        app.tabBars.buttons["Library"].tap()
        openSongs(app)
        XCTAssertTrue(app.staticTexts["libraryTrackCount"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["libraryTrackCount"].label,"2 songs")
    }
    private func openSongs(_ app: XCUIApplication) {
        let songs = app.buttons["libraryCategory-Songs"]
        XCTAssertTrue(songs.waitForExistence(timeout: 10))
        songs.tap()
        XCTAssertTrue(app.navigationBars["Songs"].waitForExistence(timeout: 10))
    }

    private func assertFooter(_ app:XCUIApplication) {
        let frame = app.frame
        for id in ["shuffleButton","repeatButton","openQueue","playbackMenu","nowPlayingDone","favoriteToggle","transportToggle"] {
            let button = app.buttons[id]
            XCTAssertTrue(button.exists); XCTAssertTrue(button.isHittable)
            // AX converts screen coordinates through floating-point transforms; 44 can return 43.99999999999997.
            // One millionth of a point tolerates numeric roundoff while retaining the 44-point requirement.
            let coordinateTolerance = 0.000001
            XCTAssertGreaterThanOrEqual(button.frame.height+coordinateTolerance,44)
            XCTAssertGreaterThanOrEqual(button.frame.width+coordinateTolerance,44)
            XCTAssertGreaterThanOrEqual(button.frame.minX,frame.minX); XCTAssertLessThanOrEqual(button.frame.maxX,frame.maxX)
            XCTAssertLessThanOrEqual(button.frame.maxY,frame.maxY)
        }
        XCTAssertLessThanOrEqual(app.buttons["transportToggle"].frame.maxY,app.buttons["shuffleButton"].frame.minY-8,"Primary transport must remain above the glass footer")
    }
    private func capture(_ app:XCUIApplication,_ title:String) {
        let attachment = XCTAttachment(screenshot:app.screenshot()); attachment.name = title; attachment.lifetime = .keepAlways; add(attachment)
    }
}
