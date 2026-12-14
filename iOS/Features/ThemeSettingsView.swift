import SwiftUI

enum ThemePair: String, CaseIterable, Identifiable {
    case coast = "Coast", studio = "Studio", desert = "Desert", bloom = "Bloom"
    case woodland = "Woodland", dusk = "Dusk", frost = "Frost", monochrome = "Monochrome"

    case tide = "Tide", amber = "Amber", orchid = "Orchid"

    case solar = "Solar"
    case reef = "Reef"
    case cherry = "Cherry"
    case alpine = "Alpine"
    case cosmos = "Cosmos"
    case citrus = "Citrus"
    case denim = "Denim"
    case velvet = "Velvet"
    var id: String { rawValue }
    var day: SoundlyTheme {
        switch self {
        case .coast: .seafoam
        case .studio: .daylight
        case .desert: .dune
        case .bloom: .petal
        case .woodland: .matcha
        case .dusk: .lilac
        case .frost: .mist
        case .monochrome: .porcelain
        case .tide: .glacier
        case .amber: .pearl
        case .orchid: .iris
        case .velvet: .blush
        case .denim: .skyline
        case .citrus: .citron
        case .cosmos: .periwinkle
        case .alpine: .willow
        case .cherry: .sorbet
        case .reef: .aquamarine
        case .solar: .apricot
        }
    }
    var night: SoundlyTheme {
        switch self {
        case .coast: .ocean
        case .studio: .ink
        case .desert: .copper
        case .bloom: .rose
        case .woodland: .forest
        case .dusk: .amethyst
        case .frost: .midnight
        case .monochrome: .oled
        case .tide: .lagoon
        case .amber: .espresso
        case .orchid: .mulberry
        case .velvet: .aubergine
        case .denim: .cobalt
        case .citrus: .moss
        case .cosmos: .nebula
        case .alpine: .spruce
        case .cherry: .bordeaux
        case .reef: .abyss
        case .solar: .ember
        }
    }
}

enum PlayerLayout: String, CaseIterable, Identifiable {
    case artwork = "Artwork", studio = "Studio", compact = "Compact", gallery = "Gallery"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .artwork: "music.note.house"
        case .studio: "slider.horizontal.below.square.filled.and.square"
        case .compact: "rectangle.compress.vertical"
        case .gallery: "photo"
        }
    }
    var description: String {
        switch self {
        case .artwork: "Large square cover and the standard playback layout."
        case .studio: "Framed controls and a prominent waveform."
        case .compact: "Smaller artwork and controls closer together."
        case .gallery: "Full-width cover that keeps the original image proportions."
        }
    }
}

enum ThemeLighting: String, CaseIterable {
    case auto = "Auto", day = "Day", night = "Night"

    var overrideScheme: ColorScheme? {
        switch self {
        case .auto: nil
        case .day: .light
        case .night: .dark
        }
    }

    func resolve(system: ColorScheme, day: SoundlyTheme, night: SoundlyTheme) -> SoundlyTheme {
        (overrideScheme ?? system) == .dark ? night : day
    }
}

enum ThemeMode: String {
    case fixed = "Fixed", paired = "Paired", custom = "Custom"
}

// Keep the existing defaults keys and raw values for upgrades.
struct ThemePreferences: DynamicProperty {
    @AppStorage("theme") var fixed: SoundlyTheme = .system
    @AppStorage("appearanceMode") var mode: ThemeMode = .fixed
    @AppStorage("themePair") var pair: ThemePair = .coast
    @AppStorage("customDayTheme") var day: SoundlyTheme = .daylight
    @AppStorage("customNightTheme") var night: SoundlyTheme = .ink
    @AppStorage("themeLighting") var lighting: ThemeLighting = .auto

    // Auto must release the presentation override so future system changes propagate.
    var preferredScheme: ColorScheme? { mode == .fixed ? fixed.scheme : lighting.overrideScheme }

    func active(system: ColorScheme) -> SoundlyTheme {
        switch mode {
        case .fixed: fixed
        case .paired: lighting.resolve(system: system, day: pair.day, night: pair.night)
        case .custom: lighting.resolve(system: system, day: day, night: night)
        }
    }
}

struct ThemeSettingsView: View {
    private var themes = ThemePreferences()
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Form {
            Section {
                Picker("Theme mode", selection: themes.$mode) {
                    Text("Single").tag(ThemeMode.fixed)
                    Text("Presets").tag(ThemeMode.paired)
                    Text("Custom").tag(ThemeMode.custom)
                }.pickerStyle(.segmented)
                if themes.mode != .fixed {
                    Picker("Appearance", selection: themes.$lighting) {
                        ForEach(ThemeLighting.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                }
                let current = themes.active(system: scheme)
                HStack {
                    swatch(current)
                    Text("Active theme")
                    Spacer()
                    Text(current.name).foregroundStyle(.secondary)
                }.accessibilityElement(children: .ignore).accessibilityLabel(current.name)
                    .accessibilityIdentifier("activeThemeName")
            } footer: {
                if themes.mode != .fixed {
                    Text("Auto follows your iPhone. Day and Night stay selected across presets and custom pairs.")
                }
            }
            if themes.mode == .paired {
                Section("Day & night palettes") {
                    ForEach(ThemePair.allCases) { option in
                        Button { themes.pair = option } label: {
                            HStack(spacing: 12) {
                                HStack(spacing: 3) {
                                    swatch(option.day)
                                    swatch(option.night)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(option.rawValue).font(.headline)
                                    Text(option.day.name + " / " + option.night.name)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                check(themes.pair == option)
                            }.frame(minHeight: 48).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier("pair-" + option.rawValue)
                            .accessibilityAddTraits(themes.pair == option ? .isSelected : [])
                    }
                }
            } else if themes.mode == .custom {
                Section("Custom pair") {
                    editor("Day", .light, themes.$day)
                    editor("Night", .dark, themes.$night)
                }
            } else {
                Section { row(.system, selection: themes.$fixed) }
                palette("Day", .light, themes.$fixed)
                palette("Night", .dark, themes.$fixed)
            }
        }.soundlySurface().navigationTitle("Themes")
    }

    private func editor(_ title: String, _ side: ColorScheme, _ selection: Binding<SoundlyTheme>) -> some View {
        NavigationLink {
            List { palette(title, side, selection) }.soundlySurface().navigationTitle(title)
        } label: {
            HStack {
                swatch(selection.wrappedValue)
                Text(title)
                Spacer()
                Text(selection.wrappedValue.name).foregroundStyle(.secondary)
            }
        }
    }

    private func palette(_ title: String, _ side: ColorScheme, _ selection: Binding<SoundlyTheme>) -> some View {
        Section {
            ForEach(SoundlyTheme.allCases.filter { $0.scheme == side }) { theme in
                row(theme, selection: selection)
            }
        } header: { Text(title) }
    }

    private func row(_ theme: SoundlyTheme, selection: Binding<SoundlyTheme>) -> some View {
        let chosen = selection.wrappedValue == theme
        return Button {
            selection.wrappedValue = theme
        } label: {
            HStack(spacing: 12) {
                swatch(theme)
                Text(theme.name)
                Spacer()
                check(chosen)
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("theme-" + theme.rawValue)
            .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    @ViewBuilder private func check(_ chosen: Bool) -> some View {
        if chosen { Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint).accessibilityHidden(true) }
    }

    private func swatch(_ theme: SoundlyTheme) -> some View {
        Image(systemName: theme.scheme == nil ? "circle.lefthalf.filled" :
                (theme.scheme == .dark ? "moon.fill" : "sun.max.fill"))
            .font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
            .frame(width: 34, height: 36).background(theme.surface, in: RoundedRectangle(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.12)) }
            .environment(\.colorScheme, theme.scheme ?? scheme)
            .accessibilityHidden(true)
    }
}
