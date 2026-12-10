import SwiftUI
import SwiftData

struct RootView: View {
    @AppStorage("theme") private var theme = SoundlyTheme.system.rawValue
    @AppStorage("appearanceMode") private var themeMode = "Fixed"
    @AppStorage("themePair") private var themePair: ThemePair = .coast
    @AppStorage("customDayTheme") private var day: SoundlyTheme = .daylight
    @AppStorage("customNightTheme") private var night: SoundlyTheme = .ink
    @AppStorage("openPlayerOnSelection") private var openPlayer = true
    @AppStorage("playbackHaptics") private var haptics = true
    @Environment(\.colorScheme) private var scheme
    @State private var nowPlaying = false
    @State private var playback = PlaybackController()
    @Environment(\.modelContext) private var context
    private var selected: PlaybackTrack? { playback.current }
    @State private var importer = ImportController()
    private var appearance: SoundlyTheme {
        switch themeMode {
        case "Paired": themePair.theme(for: scheme)
        case "Custom": scheme == .dark ? night : day
        default: SoundlyTheme(rawValue: theme) ?? .system
        }
    }
    private var fixedScheme: ColorScheme? { themeMode == "Fixed" ? appearance.scheme : nil }
    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") { NavigationStack { HomeView(select: select) } }
            Tab("Library", systemImage: "square.stack") { NavigationStack { LibraryView(select: select) } }
            Tab("Settings", systemImage: "slider.horizontal.3") { NavigationStack { SettingsView() } }
        }
        .tabViewBottomAccessory { miniPlayer }
        .environment(importer)
        .environment(playback)
        .environment(\.soundlySurface,appearance.surface)
        .task { playback.attach(context) }
        .fullScreenCover(isPresented:$nowPlaying) {
            NowPlayingView().environment(playback).environment(\.soundlySurface,appearance.surface)
                .modelContainer(context.container).tint(appearance.accent).preferredColorScheme(fixedScheme)
                #if DEBUG
                .modifier(DebugPresentation())
                #endif
        }
        .tint(appearance.accent).preferredColorScheme(fixedScheme)
        .background(appearance.surface)
        .sensoryFeedback(.selection, trigger: selected?.id) { _, _ in haptics }
        .alert("Playback",isPresented:Binding(get:{playback.error != nil && !nowPlaying},set:{ if !$0 { playback.error = nil } })) { Button("OK",role:.cancel) {} } message: { Text(playback.error ?? "") }
    }
    private var miniPlayer: some View {
        HStack(spacing:12) {
                Button { nowPlaying = true } label: {
                    HStack(spacing:12) {
                        CoverView(artwork:selected?.artwork,size:36)
                        VStack(alignment:.leading) {
                            Text(selected?.title ?? "Your music awaits").font(.subheadline.weight(.semibold)).lineLimit(1)
                            Text(selected?.artist ?? "No track selected").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                    }.frame(minHeight:44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("miniPlayerOpen").accessibilityLabel("Open Now Playing")
                    .accessibilityValue(selected.map { "\($0.title), \($0.artist)" } ?? "No track selected")
                if selected != nil {
                    Button { playback.toggle() } label: { Image(systemName:playback.audio.playing ? "pause.fill" : "play.fill").frame(width:44,height:44).contentShape(Rectangle()) }
                        .accessibilityLabel(playback.audio.playing ? "Pause" : "Play")
                    Button { playback.next() } label: { Image(systemName:"forward.end.fill").frame(width:44,height:44).contentShape(Rectangle()) }
                        .accessibilityLabel("Next")
                }
            }.buttonStyle(.plain).foregroundStyle(.primary).padding(.horizontal, 12).padding(.vertical, 5)
    }
    private func select(_ song: Song, within songs: [Song], shuffle: Bool? = nil) {
        playback.play(song, within: songs, shuffle: shuffle)
        if song.available && openPlayer { nowPlaying = true }
    }
}

struct HomeView: View {
    @AppStorage("rememberListeningHistory") private var history = true
    @Query(sort:\Song.dateAdded,order:.reverse) private var songs:[Song]
    let select: (Song, [Song], Bool?) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:28) {
                VStack(alignment:.leading,spacing:12) {
                    if songs.isEmpty {
                        Text("SOUNDLY").font(.caption.weight(.bold)).tracking(4).foregroundStyle(.tint)
                        Text("A space for\nyour sound.").font(.largeTitle.bold())
                        Text("Your music. Your files. Your sound.").foregroundStyle(.secondary)
                        AddMusicButton().buttonStyle(.glass).controlSize(.large)
                    } else {
                        HStack {
                            VStack(alignment:.leading,spacing:5) {
                                Text("Your music").font(.title2.weight(.semibold))
                                Text("\(songs.count) local songs").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer();AddMusicButton().buttonStyle(.glass)
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,12)
                if songs.isEmpty {
                    ContentUnavailableView("Make yourself at home",systemImage:"opticaldisc",description:Text("Import files or a folder to build your offline library."))
                } else {
                    HStack {
                        Button("Play library", systemImage: "play.fill") {
                            if let first = available.first { select(first, available, false) }
                        }
                        Button("Shuffle library", systemImage: "shuffle") {
                            if let first = available.randomElement() { select(first, available, true) }
                        }
                    }.buttonStyle(.glass).disabled(available.isEmpty)
                    if history {
                        section("Recently played", Array(available.filter { $0.lastPlayed != nil }.sorted {
                            ($0.lastPlayed ?? .distantPast) > ($1.lastPlayed ?? .distantPast)
                        }.prefix(12)))
                    }
                    section("Recently added", Array(available.prefix(12)))
                    section("Favorite songs", Array(available.filter(\.favorite).prefix(12)))
                }
                ImportStatusView()
            }.padding()
        }.soundlySurface().navigationTitle("Listen")
    }
    private var available: [Song] { songs.filter(\.available) }
    @ViewBuilder private func section(_ title:String,_ items:[Song])->some View {
        if !items.isEmpty {
            VStack(alignment:.leading,spacing:12) {
                Text(title).font(.title2.bold())
                ScrollView(.horizontal) {
                    HStack(alignment:.top,spacing:16) {
                        ForEach(items) { song in
                            Button { select(song, items, false) } label: {
                                VStack(alignment:.leading) {
                                    CoverView(artwork:song.artwork,size:140)
                                    Text(song.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                                    Text(song.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }.frame(width:140)
                            }.buttonStyle(.plain)
                        }
                    }
                }.scrollIndicators(.hidden)
            }
        }
    }
}

struct LibraryView: View {
    let select: (Song, [Song], Bool?) -> Void
    @Query(sort: \Song.dateAdded, order: .reverse) private var songs: [Song]
    @AppStorage("localPlaylists") private var savedPlaylists = Data()
    @AppStorage("pinnedPlaylists") private var savedPins = Data()
    @AppStorage("librarySortOrder") private var sort: LibrarySort = .title
    @State private var search = ""
    @State private var playlistAction: PlaylistEntryPoint?

    var body: some View {
        VStack(spacing: 0) {
            if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { dashboard }
            else {
                SongResults(search: search.trimmingCharacters(in: .whitespacesAndNewlines), mode: "Songs",
                            favorites: false, availableOnly: false, artworkGrid: false, sort: sort, select: select)
            }
            ImportStatusView().padding(.horizontal)
        }.soundlySurface().navigationTitle("Library")
            .searchable(text: $search, prompt: "Search your library")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    AddMusicButton(playlistAction: { playlistAction = $0 })
                }
            }
            .navigationDestination(item: $playlistAction) { action in
                PlaylistsView(entryPoint: action)
            }
    }

    private var dashboard: some View {
        List {
            let pinned = PlaylistPins.saved(savedPins)
            let playlists = (try? PlaylistExchange.saved(savedPlaylists)) ?? []
            if !pinned.isEmpty {
                let byID = Dictionary(uniqueKeysWithValues: playlists.map { ($0.id, $0) })
                let bookmarks = pinned.compactMap { byID[$0] }
                if !bookmarks.isEmpty {
                    Section("Pinned playlists") {
                        pinShelf(bookmarks)
                            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 10, trailing: 16))
                            .listRowBackground(Color.clear)
                    }
                }
            }

            Section {
                NavigationLink {
                    PlaylistsView()
                } label: {
                    Label("Playlists", systemImage: "music.note.list")
                }.accessibilityIdentifier("libraryPlaylists")
                ForEach(LibraryCategory.primary) { category in
                    categoryLink(category)
                }
            }

            if songs.isEmpty {
                ContentUnavailableView("Your library is empty", systemImage: "music.note.list",
                                       description: Text("Add music files or a folder to start your offline collection."))
                    .listRowBackground(Color.clear)
            } else {
                Section("Recently added") {
                    recentShelf
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 10, trailing: 16))
                        .listRowBackground(Color.clear)
                }
            }

            Section("More ways to browse") {
                NavigationLink {
                    SmartPlaylistsView()
                } label: {
                    Label("Smart Playlists", systemImage: "sparkles")
                }
                ForEach(LibraryCategory.secondary) { category in
                    categoryLink(category)
                }
            }
        }.listStyle(.insetGrouped).accessibilityIdentifier("libraryDashboard")
    }

    private func categoryLink(_ category: LibraryCategory) -> some View {
        NavigationLink {
            LibraryCategoryPage(category: category, select: select)
        } label: {
            Label(category.rawValue, systemImage: category.symbol)
        }.accessibilityIdentifier("libraryCategory-" + category.rawValue)
    }

    private func pinShelf(_ playlists: [LocalPlaylist]) -> some View {
        let catalog = Dictionary(uniqueKeysWithValues: songs.map { ($0.fileHash, $0) })
        return ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(playlists) { playlist in
                    Button {
                        playlistAction = .open(playlist.id)
                    } label: {
                        PlaylistBookmark(playlist: playlist, artwork: playlist.firstArtwork(in: catalog))
                    }.buttonStyle(.plain)
                        .accessibilityLabel(playlist.name)
                        .accessibilityIdentifier("libraryPinnedPlaylist")
                }
            }
        }.scrollIndicators(.hidden)
    }

    private var recentAlbums: [Song] {
        var seen = Set<AlbumKey>()
        var albums: [Song] = []
        for song in songs where song.available {
            let key = AlbumKey(title: song.album, artist: song.albumArtist)
            guard seen.insert(key).inserted else { continue }
            albums.append(song)
            if albums.count == 10 { break }
        }
        return albums
    }

    private var recentShelf: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 14)], alignment: .leading, spacing: 16) {
            ForEach(recentAlbums) { song in
                NavigationLink {
                    SongResults(search: "", mode: "Albums", favorites: false, availableOnly: false,
                                artworkGrid: false, sort: .album, album: AlbumKey(title: song.album, artist: song.albumArtist),
                                select: select)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        GeometryReader { geometry in
                            CoverView(artwork: song.artwork, size: geometry.size.width, cornerRadius: 16)
                        }.aspectRatio(1, contentMode: .fit)
                        Text(song.album.isEmpty ? "Unknown Album" : song.album)
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                        Text(song.albumArtist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(.plain)
            }
        }.accessibilityIdentifier("recentAlbumsGrid")
    }
}

private enum LibraryCategory: String, Identifiable {
    case songs = "Songs", albums = "Albums", artists = "Artists", favorites = "Favorites"
    case local = "On this iPhone", albumArtists = "Album Artists", genres = "Genres"
    case composers = "Composers", folders = "Folders"

    static let primary: [Self] = [.artists, .albums, .songs, .favorites, .local]
    static let secondary: [Self] = [.albumArtists, .genres, .composers, .folders]

    var id: String { rawValue }
    var mode: String { [.favorites, .local].contains(self) ? "Songs" : rawValue }
    var symbol: String {
        switch self {
        case .songs: "music.note"
        case .albums: "square.stack"
        case .artists: "person.2.wave.2"
        case .favorites: "heart"
        case .local: "iphone"
        case .albumArtists: "person.crop.rectangle"
        case .genres: "guitars"
        case .composers: "pencil.line"
        case .folders: "folder"
        }
    }
}

private struct LibraryCategoryPage: View {
    let category: LibraryCategory
    let select: (Song, [Song], Bool?) -> Void
    @State private var search = ""
    @AppStorage("libraryArtworkGrid") private var artworkGrid = true
    @AppStorage("librarySortOrder") private var sort: LibrarySort = .title

    var body: some View {
        SongResults(search: search.trimmingCharacters(in: .whitespacesAndNewlines), mode: category.mode,
                    favorites: category == .favorites, availableOnly: category == .local,
                    artworkGrid: artworkGrid, sort: sort, select: select)
            .navigationTitle(category.rawValue)
            .searchable(text: $search, prompt: "Filter " + category.rawValue.lowercased())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("View options", systemImage: "line.3.horizontal.decrease") {
                        if category.mode == "Songs" {
                            Picker("Sort by", selection: $sort) {
                                ForEach(LibrarySort.allCases) { Text($0.rawValue).tag($0) }
                            }
                        } else if [LibraryCategory.albums, .artists, .albumArtists].contains(category) {
                            Toggle("Artwork grid", isOn: $artworkGrid)
                        } else {
                            Picker("Track order", selection: $sort) {
                                ForEach(LibrarySort.allCases) { Text($0.rawValue).tag($0) }
                            }
                        }
                    }
                }
            }
    }
}

enum LibrarySort: String, CaseIterable, Identifiable {
    case title = "Title", artist = "Artist", album = "Album"
    case newest = "Recently added", played = "Recently played", popular = "Most played"

    var id: String { rawValue }
    var isAlphabetical: Bool { self == .title || self == .artist || self == .album }

    func indexName(for song: Song) -> String {
        switch self {
        case .artist: song.artist
        case .album: song.album
        default: song.title
        }
    }

    var descriptors: [SortDescriptor<Song>] {
        let byTitle = SortDescriptor(\Song.title)
        switch self {
        case .title: return [byTitle, SortDescriptor(\Song.artist)]
        case .artist: return [SortDescriptor(\Song.artist), byTitle]
        case .album: return [SortDescriptor(\Song.album), SortDescriptor(\Song.albumArtist),
                             SortDescriptor(\Song.discNumber), SortDescriptor(\Song.trackNumber), byTitle]
        case .newest: return [SortDescriptor(\Song.dateAdded, order: .reverse), byTitle]
        case .played: return [SortDescriptor(\Song.lastPlayed, order: .reverse), byTitle]
        case .popular: return [SortDescriptor(\Song.playCount, order: .reverse), byTitle]
        }
    }
}

struct SongBucket: Identifiable {
    let id: String
    let tracks: [Song]

    static func letter(for name: String) -> String {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .widthInsensitive], locale: .current)
        guard let first = normalized.uppercased().unicodeScalars.first, (65...90).contains(first.value) else { return "#" }
        return String(first)
    }
}

struct SongResults: View {
    @Environment(\.modelContext) private var context
    @Environment(PlaybackController.self) private var playback
    @Query private var songs: [Song]
    let mode: String
    let album: AlbumKey?
    let sort: LibrarySort
    let artworkGrid: Bool
    let search: String
    let favorites: Bool
    let availableOnly: Bool
    let select: (Song, [Song], Bool?) -> Void
    @State private var saveError = false
    @State private var playlistSong: Song?

    init(search: String, mode: String, favorites: Bool, availableOnly: Bool, artworkGrid: Bool, sort: LibrarySort,
         album: AlbumKey? = nil, select: @escaping (Song, [Song], Bool?) -> Void) {
        self.mode = mode
        self.album = album
        self.sort = sort
        self.artworkGrid = artworkGrid
        self.select = select
        self.search = search
        self.favorites = favorites
        self.availableOnly = availableOnly
        if let album {
            let title = album.title
            let artist = album.artist
            _songs = Query(filter: #Predicate<Song> { $0.album == title && $0.albumArtist == artist },
                           sort: sort.descriptors)
            return
        }
        let predicate = #Predicate<Song> { song in
            (!favorites || song.favorite) && (!availableOnly || song.available)
            && (search.isEmpty || song.title.localizedStandardContains(search) || song.artist.localizedStandardContains(search)
                || song.album.localizedStandardContains(search) || song.albumArtist.localizedStandardContains(search)
                || song.genre.localizedStandardContains(search) || song.composer.localizedStandardContains(search))
        }
        _songs = Query(filter: predicate, sort: sort.descriptors)
    }

    private var gridEligible: Bool {
        artworkGrid && search.isEmpty && !songs.isEmpty && ["Albums", "Artists", "Album Artists"].contains(mode)
    }

    var body: some View {
        Group {
            if let album {
                groupDetail(LibraryCollection(id: .album(album), title: album.title.isEmpty ? "Unknown Album" : album.title,
                                              subtitle: album.artist, tracks: albumOrder(songs)))
            } else if gridEligible { grid }
            else { songList }
        }.soundlySurface()
            .sheet(item: $playlistSong) { song in AddToPlaylistView(song: song) }
            .alert("Could not save favorite", isPresented: $saveError) { Button("OK", role: .cancel) {} }
    }

    private var songList: some View {
        let buckets = songBuckets
        let queue = buckets.isEmpty ? songs : buckets.flatMap(\.tracks)
        let hasIndex = buckets.count > 1
        return List {
            if !songs.isEmpty, mode == "Songs" {
                playbackActions(queue)
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            if !songs.isEmpty {
                Text("\(songs.count) songs").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    .accessibilityIdentifier("libraryTrackCount").listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            if songs.isEmpty {
                if !search.isEmpty { ContentUnavailableView.search(text: search) }
                else if favorites { ContentUnavailableView("No favorite songs", systemImage: "heart") }
                else if availableOnly { ContentUnavailableView("No available songs", systemImage: "externaldrive") }
                else {
                    ContentUnavailableView("Your library is empty", systemImage: "music.note.list",
                                           description: Text("Add music files or a folder to start your offline collection."))
                }
            }
            if mode == "Songs" || !search.isEmpty {
                if buckets.isEmpty {
                    ForEach(songs) { song in row(song, tracks: queue) }
                } else {
                    ForEach(buckets) { bucket in
                        Section(bucket.id) {
                            ForEach(bucket.tracks) { song in row(song, tracks: queue) }
                        }.sectionIndexLabel(hasIndex ? Text(bucket.id) : nil)
                    }
                }
            } else {
                ForEach(groups) { group in
                    NavigationLink {
                        groupDetail(group)
                    } label: {
                        HStack(spacing: 12) {
                            CoverView(artwork: group.artwork, size: 56)
                            groupText(group)
                        }.padding(.vertical, 4)
                    }.listRowBackground(Color.clear)
                }
            }
        }.listStyle(.plain)
    }

    private var songBuckets: [SongBucket] {
        guard mode == "Songs", search.isEmpty, sort.isAlphabetical else { return [] }
        let groups = Dictionary(grouping: songs) { SongBucket.letter(for: sort.indexName(for: $0)) }
        return groups.keys.sorted {
            if $0 == "#" { return false }
            if $1 == "#" { return true }
            return $0 < $1
        }.map { SongBucket(id: $0, tracks: groups[$0] ?? []) }
    }

    private func playbackActions(_ tracks: [Song]) -> some View {
        let available = tracks.filter(\.available)
        return HStack(spacing: 12) {
            shelfButton("Play", icon: "play.fill") {
                if let first = available.first { select(first, available, false) }
            }.accessibilityIdentifier("libraryPlayAll")
            shelfButton("Shuffle", icon: "shuffle") {
                let ordered = available.shuffled()
                if let first = ordered.first { select(first, ordered, false) }
            }.accessibilityIdentifier("libraryShuffleAll")
        }.disabled(available.isEmpty).padding(.vertical, 4)
    }

    private func shelfButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 46)
                .foregroundStyle(.tint)
                .background(.tint.opacity(0.11), in: RoundedRectangle(cornerRadius: 14))
        }.buttonStyle(.plain)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 16)], alignment: .leading, spacing: 20) {
                ForEach(groups) { group in
                    NavigationLink {
                        groupDetail(group)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            GeometryReader { geometry in
                                CoverView(artwork: group.artwork, size: geometry.size.width, cornerRadius: 14)
                            }.aspectRatio(1, contentMode: .fit)
                            groupText(group)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.buttonStyle(.plain).accessibilityIdentifier("libraryArtworkTile")
                }
            }.accessibilityIdentifier("libraryArtworkGrid")
        }.contentMargins(.horizontal, 18, for: .scrollContent)
    }

    private var groups: [LibraryCollection] {
        if mode == "Albums" { return albumCollections(songs) }
        let groupNames = Dictionary(grouping: songs, by: groupName)
        return groupNames.keys.sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }.map { LibraryCollection(id: .category($0), title: $0, subtitle: nil, tracks: groupNames[$0] ?? []) }
    }

    private func groupText(_ group: LibraryCollection) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(group.title).font(.headline).lineLimit(1)
            Text(group.subtitle ?? "\(group.tracks.count) songs").font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
    }

    private func groupName(_ song: Song) -> String {
        switch mode {
        case "Artists": song.artist
        case "Album Artists": song.albumArtist
        case "Genres": song.genre.isEmpty ? "Unknown Genre" : song.genre
        case "Composers": song.composer.isEmpty ? "Unknown Composer" : song.composer
        default: song.originalFolder
        }
    }

    private func albumCollections(_ tracks: [Song]) -> [LibraryCollection] {
        let albums = Dictionary(grouping: tracks) { AlbumKey(title: $0.album, artist: $0.albumArtist) }
        return albums.map { album, tracks in
            LibraryCollection(id: .album(album), title: album.title.isEmpty ? "Unknown Album" : album.title,
                              subtitle: album.artist.isEmpty ? nil : album.artist, tracks: albumOrder(tracks))
        }.sorted {
            let order = $0.title.localizedStandardCompare($1.title)
            if order != .orderedSame { return order == .orderedAscending }
            return ($0.subtitle ?? "").localizedStandardCompare($1.subtitle ?? "") == .orderedAscending
        }
    }

    private func albumOrder(_ tracks: [Song]) -> [Song] {
        tracks.sorted {
            let aDisc = max(1, $0.discNumber), bDisc = max(1, $1.discNumber)
            if aDisc != bDisc { return aDisc < bDisc }
            let aTrack = $0.trackNumber > 0 ? $0.trackNumber : Int.max
            let bTrack = $1.trackNumber > 0 ? $1.trackNumber : Int.max
            if aTrack != bTrack { return aTrack < bTrack }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    private func groupDetail(_ group: LibraryCollection) -> some View {
        let tracks = group.tracks
        let available = tracks.filter(\.available)
        return List {
            Section {
                HStack(spacing: 16) {
                    CoverView(artwork: group.artwork, size: 96)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(group.title).font(.title3.weight(.semibold))
                        if let subtitle = group.subtitle { Text(subtitle).foregroundStyle(.secondary) }
                        Text("\(tracks.count) songs").font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.vertical, 8)
                HStack {
                    Button("Play", systemImage: "play.fill") {
                        if let song = available.first { select(song, tracks, false) }
                    }
                    Button("Shuffle", systemImage: "shuffle") {
                        if let song = available.randomElement() { select(song, tracks, true) }
                    }
                }.buttonStyle(.glass).disabled(available.isEmpty)
            }
            if case .category = group.id, mode == "Artists" || mode == "Album Artists" {
                Section("Albums") {
                    ForEach(albumCollections(tracks)) { album in
                        NavigationLink {
                            AnyView(groupDetail(album))
                        } label: {
                            HStack(spacing: 12) {
                                CoverView(artwork: album.artwork, size: 48)
                                groupText(album)
                            }
                        }
                    }
                }
            }
            Section("Songs") {
                ForEach(tracks) { song in row(song, tracks: tracks) }
            }
        }.listStyle(.plain).soundlySurface().navigationTitle(group.title)
    }

    private func row(_ song: Song, tracks: [Song]) -> some View {
        HStack(spacing: 8) {
            Button { select(song, tracks, nil) } label: {
                HStack(spacing: 10) {
                    PlaylistSongLabel(song: song, artworkSize: 46)
                    Spacer(minLength: 0)
                    if song.favorite { Image(systemName: "heart.fill").foregroundStyle(.tint) }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
                .contextMenu { trackActions(song) }
            Menu {
                trackActions(song)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold)).foregroundStyle(.secondary)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel("Options for " + song.title)
                .accessibilityIdentifier("librarySongOptions")
        }.padding(.vertical, 2).listRowBackground(Color.clear)
            .swipeActions { favoriteAction(song).tint(.pink) }
    }

    @ViewBuilder private func trackActions(_ song: Song) -> some View {
        Button("Add to playlist", systemImage: "text.badge.plus") { playlistSong = song }
            .accessibilityIdentifier("libraryAddToPlaylist")
        Button("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward") { playback.playNext(song) }
            .disabled(!song.available || playback.current == nil || playback.current?.id == song.id)
        favoriteAction(song)
    }

    private func favoriteAction(_ song: Song) -> some View {
        Button(song.favorite ? "Unfavorite" : "Favorite", systemImage: song.favorite ? "heart.slash" : "heart") {
            song.favorite.toggle()
            do { try context.save() } catch { context.rollback(); saveError = true }
        }
    }
}

struct AlbumKey: Hashable {
    let title: String
    let artist: String
}

private struct LibraryCollection: Identifiable {
    enum ID: Hashable { case album(AlbumKey), category(String) }
    let id: ID
    let title: String
    let subtitle: String?
    let tracks: [Song]
    var artwork: String? { tracks.lazy.compactMap(\.artwork).first }
}

struct AddMusicButton: View {
    var playlistAction: ((PlaylistEntryPoint) -> Void)? = nil
    @Environment(\.modelContext) private var context
    @Environment(ImportController.self) private var importer
    @State private var picker:Bool?
    var body: some View {
        Menu(playlistAction == nil ? "Add Music" : "Add to Library", systemImage: "plus") {
            Section("Music") {
                Button("Select files", systemImage: "doc") { picker = false }.disabled(importer.running)
                Button("Select folder", systemImage: "folder") { picker = true }.disabled(importer.running)
            }
            if let playlistAction {
                Section("Playlists") {
                    Button("New playlist", systemImage: "plus.rectangle.on.rectangle") { playlistAction(.create) }
                    Button("Import playlist", systemImage: "square.and.arrow.down") { playlistAction(.importFile) }
                }
            }
        }.accessibilityIdentifier("libraryAdd")
        .sheet(isPresented:Binding(get:{picker != nil},set:{ if !$0 { picker = nil } })) {
            MusicDocumentPicker(folders:picker ?? false) { urls in
                picker = nil; importer.start(urls,container:context.container)
            }
        }
    }
}

struct ImportStatusView: View {
    @Environment(ImportController.self) private var importer
    var body: some View {
        if importer.running {
            HStack {
                ProgressView()
                Text("\(importer.state.processed) processed · \(importer.state.imported) imported").font(.caption)
                Button("Cancel") { importer.cancel() }
            }.padding(.vertical,8).accessibilityElement(children:.contain)
        } else if let report = importer.report {
            VStack(alignment:.leading) {
                Text(report).font(.caption).foregroundStyle(.secondary)
                if !importer.state.issues.isEmpty {
                    DisclosureGroup("Import errors (up to 20)") {
                        ForEach(Array(importer.state.issues.enumerated()),id:\.offset) { _, issue in Text(issue).font(.caption) }
                    }
                }
            }
        }
    }
}

struct SettingsView: View {
    @AppStorage("openPlayerOnSelection") private var openPlayer = true
    @AppStorage("playbackHaptics") private var haptics = true
    @AppStorage("rememberListeningHistory") private var history = true
    @Environment(\.modelContext) private var context
    @Query private var songs:[Song]
    @State private var message:String?
    @State private var busy = false
    @Environment(PlaybackController.self) private var playback
    var body: some View {
        Form {
            Section("Appearance") {
                NavigationLink("App Icon",destination:AppIconSettingsView())
                NavigationLink("Player appearance",destination:VisualizerSettingsView())
                NavigationLink { ThemeSettingsView() } label: {
                    Label("Themes", systemImage: "circle.lefthalf.filled")
                }.accessibilityIdentifier("themePicker")
            }
            Section("Library") {
                AddMusicButton()
                LabeledContent("Imported tracks",value:"\(songs.count)")
                LabeledContent("Music storage",value:ByteCountFormatter.string(fromByteCount:songs.reduce(0){$0+$1.fileSize},countStyle:.file))
                NavigationLink("Imported folders") {
                    List(Set(songs.map(\.originalFolder)).sorted(),id:\.self) { Text($0) }
                        .navigationTitle("Imported folders")
                        .safeAreaInset(edge:.bottom) { Text("These are private copies. External folders are not linked or monitored.").font(.footnote).padding().background(.regularMaterial) }
                }
                NavigationLink("Find duplicates",destination:DuplicateView()).accessibilityIdentifier("manageDuplicates")
                Button("Rescan local library") {
                    busy = true
                    let container = context.container
                    Task {
                        do {
                            let writer = await Task.detached { LibraryWriter(modelContainer:container) }.value
                            let missing = try await writer.rescan()
                            message = "\(missing) missing files. Records preserved."
                        } catch { message = "Rescan failed. Records preserved." }
                        busy = false
                    }
                }.disabled(busy)
                Button("Clear artwork cache") {
                    busy = true
                    let container = context.container
                    Task {
                        do {
                            let writer = await Task.detached { LibraryWriter(modelContainer:container) }.value
                            try await writer.clearArtwork()
                            ArtworkCache.images.removeAllObjects()
                            message = "Artwork cleared. Rescan to regenerate from your music files."
                        } catch { message = "Could not clear artwork cache." }
                        busy = false
                    }
                }.disabled(busy)
                if let message { Text(message).font(.footnote) }
                Text("Byte-identical imports are skipped automatically. Import sources are not uploaded or retained as external permissions.").font(.footnote).foregroundStyle(.secondary)
                ImportStatusView()
            }
            Section("Audio") {
                NavigationLink("Audio & Playback",destination:AudioSettingsView())
                NavigationLink { SignalPathView() } label: {
                    Label("Signal Path",systemImage:"waveform.path")
                        .frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle())
                }.accessibilityIdentifier("settingsSignalPath")
                Toggle("Open player when selecting songs", isOn: $openPlayer)
                Toggle("Track-change haptics", isOn: $haptics)
            }
            Section("Privacy") {
                Toggle("Record listening history", isOn: $history)
                Label("No accounts, analytics or trackers",systemImage:"lock.shield")
                Text("Music stays on this device. Optional LRCLIB lookup runs only when requested. Imported music is excluded from device backups.").font(.footnote)
            }
            Section("About") {
                LabeledContent("Version",value:"0.19.0 (19)")
                Text("Built with Apple frameworks. No third-party runtime code.")
            }
        }.soundlySurface().navigationTitle("Settings")
    }
}
