import SwiftUI

enum ThemePair: String, CaseIterable, Identifiable {
    case coast = "Coast", studio = "Studio", desert = "Desert", bloom = "Bloom"
    case woodland = "Woodland", dusk = "Dusk", frost = "Frost", monochrome = "Monochrome"

    case tide = "Tide", amber = "Amber", orchid = "Orchid"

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
        }
    }
    func theme(for scheme: ColorScheme) -> SoundlyTheme { scheme == .dark ? night : day }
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

struct ThemeSettingsView: View {
    @AppStorage("theme") private var theme = SoundlyTheme.system.rawValue
    @AppStorage("appearanceMode") private var mode = "Fixed"
    @AppStorage("themePair") private var pair: ThemePair = .coast
    @AppStorage("customDayTheme") private var day: SoundlyTheme = .daylight
    @AppStorage("customNightTheme") private var night: SoundlyTheme = .ink

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Appearance mode", selection: $mode) {
                    Text("Single theme").tag("Fixed")
                    Text("Day & night").tag("Paired")
                    Text("Custom pair").tag("Custom")
                }
                if mode == "Fixed" { fixedTheme }
                if mode == "Custom" {
                    Picker("Day theme", selection: $day) {
                        ForEach(SoundlyTheme.allCases.filter { $0.scheme == .light }) { Text($0.name).tag($0) }
                    }
                    Picker("Night theme", selection: $night) {
                        ForEach(SoundlyTheme.allCases.filter { $0.scheme == .dark }) { Text($0.name).tag($0) }
                    }
                    swatches(day, night)
                }
            }
            if mode == "Paired" {
                Section {
                    ForEach(ThemePair.allCases) { option in
                        Button { pair = option } label: {
                            HStack(spacing: 12) {
                                swatches(option.day, option.night)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(option.rawValue).font(.headline).foregroundStyle(.primary)
                                    Text(option.day.name + " / " + option.night.name)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if pair == option { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }.frame(minHeight: 48)
                        }.accessibilityAddTraits(pair == option ? .isSelected : [])
                    }
                } header: { Text("Day & night palettes") } footer: {
                    Text("The app switches between the two palettes with your iPhone’s appearance.")
                }
            }
        }.soundlySurface().navigationTitle("Themes")
    }

    private var fixedTheme: some View {
        Picker("Theme", selection: $theme) {
            Text("System").tag(SoundlyTheme.system.rawValue)
            Section("Light") {
                ForEach(SoundlyTheme.allCases.filter { $0.scheme == .light }) { Text($0.name).tag($0.rawValue) }
            }
            Section("Dark") {
                ForEach(SoundlyTheme.allCases.filter { $0.scheme == .dark }) { Text($0.name).tag($0.rawValue) }
            }
        }
    }

    private func swatches(_ day: SoundlyTheme, _ night: SoundlyTheme) -> some View {
        HStack(spacing: 2) {
            swatch(day, symbol: "sun.max.fill")
            swatch(night, symbol: "moon.fill")
        }.clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(.primary.opacity(0.12)) }
            .accessibilityHidden(true)
    }

    private func swatch(_ theme: SoundlyTheme, symbol: String) -> some View {
        Image(systemName: symbol).font(.caption.weight(.semibold)).foregroundStyle(theme.accent)
            .frame(width: 33, height: 34).background(theme.surface)
    }
}
