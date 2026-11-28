import SwiftUI
import SwiftData

struct LyricsView: View {
    let showArtwork: () -> Void
    @Environment(PlaybackController.self) private var playback
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lyrics: LyricsDocument?
    @State private var key: String?
    @State private var importing = false
    @State private var importKey: String?
    @State private var confirming = false
    @State private var busy = false
    @State private var error: String?
    @State private var showSources = false
    @State private var matches: [LyricsLookup.Match]?
    @State private var lookup: Task<Void, Never>?

    private var currentLine: Double? { lyrics?.cue(at: playback.audio.elapsed)?.time }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if let error {
                Text(error).font(.footnote).foregroundStyle(.secondary)
            }
            if showSources || lyrics == nil {
                ScrollView {
                    sources
                    if let matches { matchList(matches) }
                }.scrollBounceBehavior(.basedOnSize)
            } else {
                lines
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("immersiveLyrics")
        .confirmationDialog("Remove lyrics for this track?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Remove lyrics", role: .destructive, action: remove)
        }
        .task(id: playback.current?.id) {
            lookup?.cancel()
            lyrics = nil
            key = nil
            error = nil
            matches = nil
            busy = false
            showSources = false
            guard let id = playback.current?.id else { return }
            do {
                var query = FetchDescriptor<Song>(predicate: #Predicate { $0.id == id })
                query.fetchLimit = 1
                guard let song = try context.fetch(query).first else { return }
                let hash = song.fileHash
                let result: LyricsDocument?
                do { result = try await LyricsStore.shared.read(hash) }
                catch {
                    guard !Task.isCancelled else { return }
                    key = hash
                    self.error = "Could not read the saved lyrics."
                    return
                }
                guard !Task.isCancelled else { return }
                key = hash
                if let result, !result.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    lyrics = result
                }
            } catch {
                if !Task.isCancelled { self.error = "Could not read the saved lyrics." }
            }
        }
        .onDisappear { lookup?.cancel() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data], onCompletion: importFile)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: showArtwork) {
                CoverView(artwork: playback.current?.artwork, size: 48)
            }.buttonStyle(.plain).accessibilityLabel("Show artwork").accessibilityIdentifier("returnToCover")
            VStack(alignment: .leading, spacing: 3) {
                Text(lyrics?.cues.isEmpty == false ? "Synced Lyrics" : "Lyrics")
                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
                Text(playback.current?.title ?? "").font(.headline).lineLimit(1)
            }
            Spacer(minLength: 0)
            Menu("Lyrics options", systemImage: "ellipsis") {
                if lyrics != nil {
                    Button(showSources ? "Back to lyrics" : "Replace lyrics", systemImage: "text.badge.plus") {
                        showSources.toggle()
                        matches = nil
                    }.disabled(busy)
                    Button("Remove local lyrics", role: .destructive) { confirming = true }.disabled(busy)
                }
                Button("Import LRC / TXT", systemImage: "square.and.arrow.down", action: prepareImport)
                    .disabled(busy || key == nil)
            }.labelStyle(.iconOnly).frame(width: 44, height: 44)
        }.padding(.bottom, 4)
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(lyrics == nil ? "Add lyrics" : "Replace lyrics").font(.title.bold())
            PasteButton(payloadType: String.self) { values in
                if let first = values.first { handlePaste(first) }
            }.disabled(busy || key == nil)
            Text("Paste plain lyrics, timestamped LRC text, or a LRCLIB track link.")
                .font(.footnote).foregroundStyle(.secondary)
            Button("Search LRCLIB", systemImage: "magnifyingglass") { beginLookup() }
                .buttonStyle(.glass).disabled(busy || key == nil)
            Text("Search sends this song’s title and artist to LRCLIB. Saved lyrics are available offline.")
                .font(.footnote).foregroundStyle(.secondary)
            if busy { ProgressView() }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14)
    }

    private func matchList(_ results: [LyricsLookup.Match]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if results.isEmpty {
                Text("No lyrics found. Try pasting lyrics or check the song’s tags.").foregroundStyle(.secondary)
            }
            ForEach(results) { match in
                Button {
                    save(timed: match.syncedLyrics, plain: match.plainLyrics)
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(match.trackName).font(.headline).foregroundStyle(.primary)
                        Text([match.artistName, match.albumName, durationLabel(match)].compactMap { $0 }
                            .filter { !$0.isEmpty }.joined(separator: " · "))
                        Text(match.hasTimedLyrics ? "Use synced lyrics" : "Use plain lyrics").foregroundStyle(.tint)
                    }.font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12).background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain).disabled(busy)
            }
        }
    }

    private func durationLabel(_ match: LyricsLookup.Match) -> String? {
        guard let seconds = match.duration, seconds.isFinite, (0...86_400).contains(seconds) else { return nil }
        let label = NowPlayingView.time(seconds)
        let duration = playback.audio.duration
        return duration > 0 && abs(duration - seconds) > 2 ? label + " · Different duration" : label
    }

    private var lines: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    if let lyrics {
                        if lyrics.cues.isEmpty {
                            Text(lyrics.text).font(.title2.weight(.medium)).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(lyrics.cues) { cue in
                                let isCurrent = currentLine == cue.time
                                Button { playback.seek(cue.time) } label: {
                                    Text(cue.text.isEmpty ? "♪" : cue.text)
                                        .font(.title2.weight(isCurrent ? .bold : .semibold))
                                        .foregroundStyle(isCurrent ? Color.primary : Color.secondary)
                                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                        .contentShape(Rectangle())
                                }.buttonStyle(.plain).disabled(playback.busy).id(cue.time)
                                    .accessibilityValue(isCurrent ? "Current line" : "")
                            }
                        }
                    }
                }.padding(.vertical, 16).padding(.trailing, 6)
            }.onChange(of: currentLine, initial: true) { _, time in
                guard let time else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                    proxy.scrollTo(time, anchor: .center)
                }
            }
        }
    }

    private func handlePaste(_ value: String) {
        if let id = LyricsLookup.trackID(from: value) {
            beginLookup(id: id)
        } else {
            save(timed: value, plain: value)
        }
    }

    private func beginLookup(id: Int? = nil) {
        guard let track = playback.current, !busy else { return }
        let duration = playback.audio.duration
        busy = true
        error = nil
        matches = nil
        lookup = Task {
            defer { if !Task.isCancelled { busy = false } }
            do {
                let results: [LyricsLookup.Match]
                if let id { results = try await LyricsLookup.lookup(id) }
                else { results = try await LyricsLookup.search(title: track.title, artist: track.artist, duration: duration) }
                guard !Task.isCancelled, playback.current?.id == track.id else { return }
                matches = results
            } catch {
                guard !Task.isCancelled, playback.current?.id == track.id else { return }
                self.error = (error as? LyricsLookup.LookupError)?.localizedDescription
                    ?? "Could not reach LRCLIB. You can still paste or import lyrics."
            }
        }
    }

    private func save(timed: String?, plain: String?) {
        guard let key, !busy else { return }
        busy = true
        Task {
            do { finish(try await LyricsStore.shared.writeText(key, timed: timed, plain: plain), key: key) }
            catch { fail("Could not save these lyrics. Try plain text or LRC up to 1 MiB.", key: key) }
        }
    }

    private func finish(_ document: LyricsDocument, key: String) {
        guard self.key == key else { return }
        lyrics = document
        busy = false
        showSources = false
        matches = nil
        error = nil
    }

    private func fail(_ message: String, key: String) {
        guard self.key == key else { return }
        error = message
        busy = false
    }

    private func remove() {
        guard let key, !busy else { return }
        busy = true
        Task {
            do {
                try await LyricsStore.shared.remove(key)
                guard self.key == key else { return }
                lyrics = nil
                busy = false
                error = nil
            } catch { fail("Could not remove lyrics.", key: key) }
        }
    }

    private func prepareImport() {
        importKey = key
        importing = true
    }

    private func importFile(_ result: Result<URL, Error>) {
        guard let key = importKey, case .success(let url) = result else { return }
        busy = true
        Task {
            do {
                let ext = url.pathExtension.lowercased()
                guard ["lrc", "txt"].contains(ext) else { throw CocoaError(.fileReadUnknown) }
                let bytes = try await Task.detached { try LyricsStore.readSource(url) }.value
                guard bytes.count <= 1_048_576, let text = String(data: bytes, encoding: .utf8) else {
                    throw LyricsError.invalidEncoding
                }
                let document = try await LyricsStore.shared.writeText(key, timed: ext == "lrc" ? text : nil, plain: text)
                finish(document, key: key)
            } catch { fail("Import failed. Use a UTF-8 LRC or TXT file up to 1 MiB.", key: key) }
        }
    }
}
