import SwiftUI

enum SoundlyTheme: String, CaseIterable, Identifiable {
    case system, light, dark, oled, ocean, sunset, amethyst, forest, rose, graphite, ivory, midnight
    case porcelain, mist, linen, matcha, lavender, petal
    case daylight, seafoam, dune, lilac, ink, copper
    case glacier, lagoon, pearl, espresso, iris, mulberry
    case apricot, ember
    case aquamarine, abyss
    case sorbet, bordeaux
    case willow, spruce
    case periwinkle, nebula
    case citron, moss
    case skyline, cobalt
    case blush, aubergine
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var scheme: ColorScheme? {
        switch self { case .system: nil; case .light, .ivory, .porcelain, .mist, .linen, .matcha, .lavender, .petal, .daylight, .seafoam, .dune, .lilac, .glacier, .pearl, .apricot, .aquamarine, .sorbet, .willow, .periwinkle, .citron, .skyline, .blush, .iris: .light; default: .dark }
    }
    var accent: Color {
        switch self {
        case .ocean: .cyan; case .sunset: .orange; case .amethyst: .purple
        case .forest: .green; case .rose: .pink; case .graphite: .white
        case .ivory, .linen: Color(red: 0.50, green: 0.31, blue: 0.17)
        case .porcelain: Color(red: 0.02, green: 0.44, blue: 0.40)
        case .mist: Color(red: 0.14, green: 0.37, blue: 0.65)
        case .matcha: Color(red: 0.24, green: 0.40, blue: 0.19)
        case .lavender: Color(red: 0.39, green: 0.29, blue: 0.63)
        case .petal: Color(red: 0.60, green: 0.23, blue: 0.36)
        case .daylight: Color(red: 0.22, green: 0.32, blue: 0.58)
        case .seafoam: Color(red: 0.03, green: 0.43, blue: 0.36)
        case .dune: Color(red: 0.49, green: 0.29, blue: 0.16)
        case .lilac: Color(red: 0.37, green: 0.25, blue: 0.59)
        case .ink: Color(red: 0.53, green: 0.72, blue: 1)
        case .copper: Color(red: 1, green: 0.64, blue: 0.43)
        case .glacier: Color(red: 0.03, green: 0.36, blue: 0.57)
        case .lagoon: Color(red: 0.39, green: 0.88, blue: 0.96)
        case .pearl: Color(red: 0.55, green: 0.31, blue: 0.09)
        case .espresso: Color(red: 1, green: 0.75, blue: 0.49)
        case .iris: Color(red: 0.37, green: 0.25, blue: 0.70)
        case .mulberry: Color(red: 1, green: 0.62, blue: 0.88)
        case .apricot: Color(red: 0.639, green: 0.231, blue: 0.051)
        case .ember: Color(red: 1.000, green: 0.588, blue: 0.396)
        case .aquamarine: Color(red: 0.000, green: 0.416, blue: 0.451)
        case .abyss: Color(red: 0.302, green: 0.910, blue: 0.863)
        case .sorbet: Color(red: 0.722, green: 0.098, blue: 0.282)
        case .bordeaux: Color(red: 1.000, green: 0.451, blue: 0.584)
        case .willow: Color(red: 0.129, green: 0.408, blue: 0.286)
        case .spruce: Color(red: 0.451, green: 0.906, blue: 0.686)
        case .periwinkle: Color(red: 0.275, green: 0.259, blue: 0.725)
        case .nebula: Color(red: 0.694, green: 0.631, blue: 1.000)
        case .citron: Color(red: 0.325, green: 0.400, blue: 0.000)
        case .moss: Color(red: 0.773, green: 0.929, blue: 0.357)
        case .skyline: Color(red: 0.000, green: 0.357, blue: 0.725)
        case .cobalt: Color(red: 0.439, green: 0.714, blue: 1.000)
        case .blush: Color(red: 0.580, green: 0.133, blue: 0.475)
        case .aubergine: Color(red: 0.953, green: 0.596, blue: 1.000)
        case .midnight: .indigo; default: .mint
        }
    }
    var surface: Color {
        switch self {
        case .apricot: Color(red: 1.000, green: 0.949, blue: 0.898)
        case .ember: Color(red: 0.153, green: 0.086, blue: 0.071)
        case .aquamarine: Color(red: 0.882, green: 0.980, blue: 0.976)
        case .abyss: Color(red: 0.012, green: 0.114, blue: 0.153)
        case .sorbet: Color(red: 1.000, green: 0.925, blue: 0.937)
        case .bordeaux: Color(red: 0.157, green: 0.051, blue: 0.110)
        case .willow: Color(red: 0.918, green: 0.965, blue: 0.937)
        case .spruce: Color(red: 0.035, green: 0.122, blue: 0.098)
        case .periwinkle: Color(red: 0.933, green: 0.941, blue: 1.000)
        case .nebula: Color(red: 0.078, green: 0.067, blue: 0.204)
        case .citron: Color(red: 0.965, green: 0.980, blue: 0.871)
        case .moss: Color(red: 0.094, green: 0.122, blue: 0.031)
        case .skyline: Color(red: 0.906, green: 0.953, blue: 1.000)
        case .cobalt: Color(red: 0.024, green: 0.078, blue: 0.212)
        case .blush: Color(red: 1.000, green: 0.925, blue: 0.980)
        case .aubergine: Color(red: 0.149, green: 0.055, blue: 0.180)
        case .system, .light, .dark: Color(uiColor:.systemBackground)
        case .oled: .black
        case .ocean: Color(red:0.025,green:0.09,blue:0.14)
        case .sunset: Color(red:0.15,green:0.055,blue:0.035)
        case .amethyst: Color(red:0.09,green:0.04,blue:0.16)
        case .forest: Color(red:0.025,green:0.10,blue:0.065)
        case .rose: Color(red:0.15,green:0.035,blue:0.085)
        case .graphite: Color(white:0.08)
        case .ivory: Color(red:0.98,green:0.95,blue:0.88)
        case .midnight: Color(red:0.025,green:0.035,blue:0.11)
        case .porcelain: Color(white: 0.985)
        case .mist: Color(red: 0.945, green: 0.970, blue: 0.995)
        case .linen: Color(red: 0.983, green: 0.966, blue: 0.938)
        case .matcha: Color(red: 0.947, green: 0.975, blue: 0.933)
        case .lavender: Color(red: 0.962, green: 0.947, blue: 0.988)
        case .petal: Color(red: 0.990, green: 0.948, blue: 0.961)
        case .daylight: Color(red: 0.979, green: 0.981, blue: 0.990)
        case .seafoam: Color(red: 0.925, green: 0.979, blue: 0.961)
        case .dune: Color(red: 0.986, green: 0.949, blue: 0.888)
        case .lilac: Color(red: 0.984, green: 0.968, blue: 1)
        case .ink: Color(red: 0.035, green: 0.061, blue: 0.104)
        case .copper: Color(red: 0.130, green: 0.072, blue: 0.055)
        case .glacier: Color(red: 0.923, green: 0.969, blue: 0.989)
        case .lagoon: Color(red: 0.035, green: 0.109, blue: 0.135)
        case .pearl: Color(red: 0.992, green: 0.973, blue: 0.930)
        case .espresso: Color(red: 0.117, green: 0.073, blue: 0.050)
        case .iris: Color(red: 0.947, green: 0.943, blue: 0.990)
        case .mulberry: Color(red: 0.150, green: 0.060, blue: 0.117)
        }
    }
}

private struct SoundlySurfaceKey: EnvironmentKey { static let defaultValue = Color(uiColor:.systemBackground) }
extension EnvironmentValues {
    var soundlySurface: Color {
        get { self[SoundlySurfaceKey.self] }
        set { self[SoundlySurfaceKey.self] = newValue }
    }
}
struct SoundlySurface: ViewModifier {
    @Environment(\.soundlySurface) private var surface
    func body(content:Content)->some View { content.scrollContentBackground(.hidden).background(surface) }
}
extension View { func soundlySurface()->some View { modifier(SoundlySurface()) } }

@MainActor
enum ArtworkCache {
    static let images: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 48; cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()
}

struct CoverView: View {
    var artwork: String? = nil
    var size: CGFloat = 56
    var cornerRadius:CGFloat? = nil
    var fitArtwork = false
    var width: CGFloat? = nil
    @State private var image: UIImage?
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.13).fill(.tint.opacity(0.13))
            if let image {
                Image(uiImage:image).resizable().aspectRatio(contentMode:fitArtwork ? .fit : .fill)
            } else {
                Image(systemName: "waveform").font(.system(size: size * 0.35)).foregroundStyle(.tint)
            }
        }
        .frame(width:width ?? size,height:size).clipShape(RoundedRectangle(cornerRadius:cornerRadius ?? size * 0.13))
        .accessibilityHidden(true)
        .task(id:artwork) {
            image = nil
            guard let artwork else { return }
            if let cached = ArtworkCache.images.object(forKey:artwork as NSString) { image = cached; return }
            let data = await Task.detached {
                guard let url = try? LibraryPaths.directory("Artwork").appendingPathComponent(artwork) else { return Data?.none }
                return try? Data(contentsOf:url)
            }.value
            guard !Task.isCancelled, let data, let loaded = UIImage(data:data) else { return }
            ArtworkCache.images.setObject(loaded,forKey:artwork as NSString,cost:Int(loaded.size.width * loaded.size.height * 4))
            image = loaded
        }
    }
}
