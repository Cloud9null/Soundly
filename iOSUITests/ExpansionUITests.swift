import XCTest

@MainActor final class ExpansionUITests:XCTestCase {
    func testSyncedLyricsShortcutFromNowPlaying() {
        let app = XCUIApplication()
        app.launchArguments = ["--soundly-fixtures", "--soundly-lyrics"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout: 30))
        app.tabBars.buttons["Library"].tap()
        app.buttons["libraryCategory-Songs"].tap()
        app.staticTexts["Reference 1"].firstMatch.tap()

        let lyrics = app.buttons["openLyrics"]
        XCTAssertTrue(lyrics.waitForExistence(timeout: 10))
        app.buttons["expandArtwork"].tap()
        XCTAssertTrue(app.staticTexts["Synced Lyrics"].waitForExistence(timeout: 10))
        let reader = app.descendants(matching: .any)["immersiveLyrics"].firstMatch
        XCTAssertTrue(reader.exists)
        XCTAssertGreaterThan(reader.frame.width, app.frame.width * 0.82)
        XCTAssertTrue(app.buttons["transportToggle"].isHittable)
        XCTAssertTrue(app.buttons["Opening line"].exists)
        app.buttons["Second line"].tap()
        let activeLine = NSPredicate(format: "value == %@", "Current line")
        let highlight = XCTNSPredicateExpectation(predicate: activeLine, object: app.buttons["Second line"])
        XCTAssertEqual(XCTWaiter.wait(for: [highlight], timeout: 8), .completed)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Synced lyrics"
        shot.lifetime = .keepAlways
        add(shot)
        lyrics.tap()
        XCTAssertTrue(app.buttons["expandArtwork"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Synced Lyrics"].exists)
    }
    func testPlaylistCreationTrackSelectionAndPersistence() {
        let app = XCUIApplication(); app.launchArguments = ["--soundly-fixtures"]; app.launch()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout:30))
        app.tabBars.buttons["Library"].tap()
        app.buttons["libraryAdd"].tap()
        app.buttons["New playlist"].tap()
        XCTAssertTrue(app.navigationBars["Playlists"].waitForExistence(timeout: 8))
        let name = "Travel-"+String(UUID().uuidString.prefix(6))
        XCTAssertTrue(app.textFields["playlistName"].waitForExistence(timeout: 10))
        app.textFields["playlistName"].tap(); app.textFields["playlistName"].typeText(String(name))
        app.buttons["createPlaylist"].tap(); app.buttons[String(name)].tap()
        XCTAssertTrue(app.navigationBars[String(name)].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["Export M3U8"].exists)
        app.buttons["playlistAddSongs"].tap()
        XCTAssertTrue(app.navigationBars["Add songs"].waitForExistence(timeout: 5))
        app.buttons.containing(NSPredicate(format:"label CONTAINS %@","Reference 1")).firstMatch.tap()
        app.buttons.containing(NSPredicate(format:"label CONTAINS %@","Reference 2")).firstMatch.tap()
        app.buttons["addSelectedSongs"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format:"label CONTAINS[c] %@","Tracks · 2")).firstMatch.waitForExistence(timeout: 5))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Playlist after adding two tracks"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.buttons["playlistPinToggle"].tap()
        XCTAssertTrue(app.staticTexts["Pinned to Library"].waitForExistence(timeout: 8))
        app.terminate(); app.launch(); XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout:30))
        app.tabBars.buttons["Library"].tap()
        let shortcut = app.buttons.matching(identifier: "libraryPinnedPlaylist")
            .matching(NSPredicate(format: "label == %@", name)).firstMatch
        XCTAssertTrue(shortcut.waitForExistence(timeout: 8))
        shortcut.tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 8))
        app.navigationBars[name].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 8))

        app.buttons["libraryCategory-Songs"].tap()
        let options = app.buttons.matching(identifier: "librarySongOptions")
            .matching(NSPredicate(format: "label == %@", "Options for Reference 3")).firstMatch
        XCTAssertTrue(options.waitForExistence(timeout: 5))
        options.tap()
        app.buttons["libraryAddToPlaylist"].tap()
        XCTAssertTrue(app.navigationBars["Add to playlist"].waitForExistence(timeout: 5))
        app.buttons[name].tap()
        XCTAssertTrue(app.navigationBars["Songs"].waitForExistence(timeout: 5))
        app.navigationBars["Songs"].buttons.firstMatch.tap()
        app.buttons["libraryPlaylists"].tap()
        app.buttons[name].tap()
        XCTAssertTrue(app.staticTexts["Tracks · 3"].waitForExistence(timeout: 5))
    }
}
