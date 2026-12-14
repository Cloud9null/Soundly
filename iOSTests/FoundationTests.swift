import SwiftUI
import XCTest
@testable import Soundly

final class FoundationTests: XCTestCase {
    func testAppearanceChoicesAreStableAndDistinct() {
        let themes = SoundlyTheme.allCases
        XCTAssertEqual(Set(themes.map(\.rawValue)).count, themes.count)
        for previous in ["system", "light", "dark", "oled", "ocean", "sunset", "amethyst", "forest", "rose", "graphite", "ivory", "midnight"] {
            XCTAssertNotNil(SoundlyTheme(rawValue: previous))
        }
        for theme in [SoundlyTheme.porcelain, .mist, .linen, .matcha, .lavender, .petal] {
            XCTAssertEqual(theme.scheme, .light, theme.rawValue)
        }
        XCTAssertNil(SoundlyTheme.system.scheme)
        XCTAssertEqual(SoundlyTheme.oled.scheme, .dark)
    }
}

extension FoundationTests {
    @MainActor
    func testManualAndAutomaticLightingAcrossEveryPair() {
        XCTAssertNil(ThemeLighting.auto.overrideScheme)
        XCTAssertEqual(ThemeLighting.day.overrideScheme, .light)
        XCTAssertEqual(ThemeLighting.night.overrideScheme, .dark)
        for pair in ThemePair.allCases {
            XCTAssertEqual(pair.day.scheme, .light)
            XCTAssertEqual(pair.night.scheme, .dark)
            for system in [ColorScheme.light, .dark] {
                XCTAssertEqual(ThemeLighting.auto.resolve(system: system, day: pair.day, night: pair.night),
                               system == .dark ? pair.night : pair.day)
                XCTAssertEqual(ThemeLighting.day.resolve(system: system, day: pair.day, night: pair.night), pair.day)
                XCTAssertEqual(ThemeLighting.night.resolve(system: system, day: pair.day, night: pair.night), pair.night)
            }
        }
    }
}
