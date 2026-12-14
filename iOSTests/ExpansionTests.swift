import XCTest
import AVFoundation
import UIKit
import MediaPlayer
@testable import Soundly

final class ExpansionTests:XCTestCase {
    @MainActor func testSystemArtworkCanBeRequestedOffMainActor() async throws {
        let image = try XCTUnwrap(UIImage(systemName:"play.fill"))
        let box = ArtworkTestBox(SystemArtwork.make(image))
        let present = await Task.detached { box.value.image(at:CGSize(width:64,height:64)) != nil }.value
        XCTAssertTrue(present)
    }
    @MainActor func testAlternateIconsArePackaged() throws {
        let icons = try XCTUnwrap(Bundle.main.infoDictionary?["CFBundleIcons"] as? [String:Any])
        let alternatives = try XCTUnwrap(icons["CFBundleAlternateIcons"] as? [String:Any])
        for name in ["Aurora","Pulse","Orbit","Signature","Glacier","NeonS","Circuit","Hologram","Midnight"] {
            XCTAssertNotNil(alternatives["AppIcon-"+name])
            let preview = try XCTUnwrap(UIImage(named:"IconPreview-"+name))
            let attachment = XCTAttachment(image:preview);attachment.name = "App icon — "+name;attachment.lifetime = .keepAlways;add(attachment)
        }
    }
    func testIntegrityOverridesEQAndMalformedGainsAreClamped() {
        var value = AudioSettings(); value.equalizer = true; value.gains = [6]
        XCTAssertFalse(value.processing)
        value.integrity = false; XCTAssertTrue(value.validated.processing)
        value.gains = [.nan,100,-100]; XCTAssertEqual(value.validated.gains,[0,6,-12,0,0])
    }
    func testUpgradePreservesAudioPreferencesAndGatesFixedUSBRate() throws {
        let legacy = Data(#"{"integrity":false,"equalizer":true,"gains":[0,0,3,0,0]}"#.utf8)
        var settings = try JSONDecoder().decode(AudioSettings.self, from: legacy)
        XCTAssertTrue(settings.processing)
        XCTAssertEqual(settings.usbRate, .source)
        XCTAssertEqual(settings.buffer, .automatic)
        XCTAssertTrue(settings.usesDirectPath)
        XCTAssertFalse(settings.enforcesNativeUSB)
        settings.requireNativeUSB = true
        XCTAssertFalse(settings.enforcesNativeUSB)

        settings.usbRate = .standard
        settings.buffer = .stable
        XCTAssertEqual(settings.requestedRate(source: 96_000, usb: true), 48_000)
        XCTAssertEqual(settings.requestedRate(source: 96_000, usb: false), 96_000)
        settings.integrity = true
        settings.preferDirect = false
        XCTAssertEqual(settings.requestedRate(source: 96_000, usb: true), 96_000)
        XCTAssertTrue(settings.usesDirectPath)
        XCTAssertTrue(settings.enforcesNativeUSB)
        XCTAssertFalse(settings.processing)
        XCTAssertEqual(try JSONDecoder().decode(AudioSettings.self, from: JSONEncoder().encode(settings)), settings)
    }
    func testPlaylistRoundtripPreservesOrderAndRejectsInvalidExchange() throws {
        let first = LocalPlaylist(name:"Travel",hashes:["b","a"])
        let bytes = try JSONEncoder().encode(PlaylistExchange(playlists:[first,LocalPlaylist(name:"Home")]))
        XCTAssertEqual(try PlaylistExchange.decode(bytes).playlists,[first,LocalPlaylist(id:try PlaylistExchange.decode(bytes).playlists[1].id,name:"Home")])
        let invalid = try JSONEncoder().encode(PlaylistExchange(playlists:[LocalPlaylist(name:"",hashes:[])]))
        XCTAssertThrowsError(try PlaylistExchange.decode(invalid))
    }
    func testActualEQGraphAndIntegrityBypass() async throws {
        let name = UUID().uuidString+".wav"
        let url = try LibraryPaths.directory("Music").appendingPathComponent(name)
        defer { try? FileManager.default.removeItem(at:url) }
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate:48000,channels:2))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat:format,frameCapacity:48000)); buffer.frameLength = 48000
        for c in 0..<2 { for i in 0..<48000 { buffer.floatChannelData![c][i] = Float(sin(Double(i)*0.1))*0.01 } }
        do { let file = try AVAudioFile(forWriting:url,settings:format.settings); try file.write(from:buffer) }
        let track = PlaybackTrack(id:UUID(),filename:name,title:"EQ test",artist:"Reference",album:"Test",artwork:nil,sourceQuality:"PCM")
        let audio = AudioTransport(); var settings = AudioSettings()
        settings.integrity = false; settings.equalizer = true; settings.gains[2] = 3
        await audio.setSettings(settings)
        let processed = try await audio.load(track)
        XCTAssertEqual(processed.signalPath.graphPath,.equalizer)
        XCTAssertEqual(processed.signalPath.snapshot.processing,.applied)
        await audio.stop()
        settings.integrity = true; await audio.setSettings(settings)
        let bypassed = try await audio.load(track)
        XCTAssertNotEqual(bypassed.signalPath.graphPath,.equalizer)
        XCTAssertEqual(bypassed.signalPath.snapshot.processing,.bypassed)
        await audio.stop()
    }
    func testUSBGuardChecksObservedPCMFormatAndGain() throws {
        let source = try PCMFormat(sampleRate: 96_000, channels: 2, bitDepth: 24, representation: .signedInteger)
        let client = try PCMFormat(sampleRate: 96_000, channels: 2, bitDepth: 32, representation: .floatingPoint)
        var report = LiveSignalPath()
        report.graphPath = .direct
        report.outputNodeInput = client
        report.snapshot = SignalPathSnapshot(source: source, sourceIsLossless: true, decoderOutput: client,
                                            engineOutput: client, processing: .bypassed, engineGain: 1,
                                            sessionIsActive: true, sessionSampleRate: 96_000, sessionChannels: 2,
                                            route: .usbAudio, deviceOutput: client)
        XCTAssertNil(AudioOutputPolicyError.rejection(for: report))
        report.snapshot.deviceOutput = source
        XCTAssertEqual(AudioOutputPolicyError.rejection(for: report), .formatChanged)
        report.snapshot.deviceOutput = client
        report.snapshot.engineGain = 0.8
        XCTAssertEqual(AudioOutputPolicyError.rejection(for: report), .directPathUnavailable)
        report.snapshot.engineGain = 1
        report.snapshot.sessionSampleRate = 48_000
        XCTAssertEqual(AudioOutputPolicyError.rejection(for: report), .rateMismatch(96_000, 48_000, 96_000))
        report.snapshot.route = .bluetoothA2DP
        XCTAssertEqual(AudioOutputPolicyError.rejection(for: report), .usbRequired)
    }

    func testPinnedPlaylistsRetainOrderAndIgnoreInvalidStorage() throws {
        let ids = (0..<8).map { _ in UUID() }
        let data = try JSONEncoder().encode([ids[0], ids[0]] + Array(ids.dropFirst()))
        XCTAssertEqual(PlaylistPins.saved(data), Array(ids.prefix(PlaylistPins.limit)))
        XCTAssertEqual(PlaylistPins.saved(PlaylistPins.encoded(ids)), Array(ids.prefix(PlaylistPins.limit)))
        XCTAssertEqual(PlaylistPins.saved(PlaylistPins.encoded([ids[0]])), [ids[0]])
        XCTAssertTrue(PlaylistPins.saved(Data("invalid".utf8)).isEmpty)
    }

    func testLibraryAlphabeticalIndexHandlesAccentsAndNumbers() {
        XCTAssertEqual(SongBucket.letter(for: " Élan"), "E")
        XCTAssertEqual(SongBucket.letter(for: "Ａlbum"), "A")
        XCTAssertEqual(SongBucket.letter(for: "1999"), "#")
        XCTAssertEqual(SongBucket.letter(for: ""), "#")
    }

    func testPastedLyricsPreferTimecodesAndFailedEditsPreserveTheFile() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = LyricsStore(directory: directory)
        let key = "test"
        let lrc = "[00:03.25]Opening\n[00:07]Second"
        let timed = try await store.writeText(key, timed: lrc, plain: lrc)
        XCTAssertEqual(timed.cue(at: 4)?.text, "Opening")
        do {
            _ = try await store.writeText(key, timed: "   ", plain: nil)
            XCTFail("An empty edit must not replace saved lyrics")
        } catch {}
        let persisted = try await store.read(key)
        XCTAssertEqual(persisted, timed)
        let plain = try await store.writeText(key, timed: nil, plain: "Plain lyrics")
        XCTAssertEqual(plain.text, "Plain lyrics")
        XCTAssertTrue(plain.cues.isEmpty)
    }

    func testPastedLRCLIBLinksAllowOnlyHTTPSRecordURLs() {
        XCTAssertEqual(LyricsLookup.trackID(from: "https://lrclib.net/tracks/123"), 123)
        XCTAssertNil(LyricsLookup.trackID(from: "https://lrclib.net.example.org/tracks/123"))
        XCTAssertNil(LyricsLookup.trackID(from: "http://lrclib.net/tracks/123"))
        XCTAssertNil(LyricsLookup.trackID(from: "https://lrclib.net/search"))
    }

    func testRhythmOnsetsStaySilentUnlessAudioChanges() {
        var band = [Float](repeating: 0, count: 90)
        for i in 10..<40 { band[i] = 0.9 }
        for i in 60..<63 { band[i] = 0.7 }
        let hits = SourceEnvelope.onsets(band, interval: 0.01, floor: 0.015)
        XCTAssertEqual(hits[9], 0)
        XCTAssertGreaterThan(hits[10], 0.95)
        XCTAssertLessThan(hits[39], 0.04)
        XCTAssertLessThan(hits[59], 0.01)
        XCTAssertGreaterThan(hits[60], 0.9)
        XCTAssertEqual(SourceEnvelope.onsets([0, 0, 0], interval: 0.01, floor: 0.015), [0, 0, 0])
    }

    func testSourceEnvelopeUsesActualDecodedSamples() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".wav")
        defer { try? FileManager.default.removeItem(at:url) }
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate:44100,channels:1))
        let frames: AVAudioFrameCount = 44_100
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let channel = try XCTUnwrap(buffer.floatChannelData)[0]
        for i in 0..<Int(frames) {
            let time = Double(i) / format.sampleRate
            channel[i] = (0.25..<0.42).contains(time) ? Float(0.6 * sin(2 * .pi * 90 * time)) : 0
        }
        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: buffer)
        }
        let waveform = try SourceEnvelope.analyze(url)
        XCTAssertEqual(waveform.levels.count, 100)
        XCTAssertEqual(waveform.levels.first, 0)
        XCTAssertEqual(waveform.levels.last, 0)
        XCTAssertEqual(waveform.pulse(at: 0.12), 0)
        XCTAssertGreaterThan(waveform.pulse(at: 0.26), 0.5)
        XCTAssertLessThan(waveform.pulse(at: 0.95), 0.03)
        let before = waveform.flow(at: 0.12)
        let hit = waveform.flow(at: 0.26)
        let trail = waveform.flow(at: 0.61)
        XCTAssertEqual(before.max(), 0)
        XCTAssertGreaterThan(hit.max() ?? 0, 0.75)
        XCTAssertGreaterThan(trail.max() ?? 0, 0.45)
        XCTAssertLessThan(trail.first ?? 1, trail.max() ?? 0)
        XCTAssertEqual(waveform.pulse(at: 0.12, rhythm: .bass), 0)
        XCTAssertEqual(waveform.pulse(at: 0.12, rhythm: .dynamics), 0)
        XCTAssertGreaterThan(waveform.pulse(at: 0.26, rhythm: .bass), 0.65)
        XCTAssertLessThan(waveform.pulse(at: 0.40, rhythm: .bass), 0.4)
        XCTAssertGreaterThan(waveform.pulse(at: 0.30, rhythm: .dynamics), 0.8)
    }
}

// Read-only test handle: MediaPlayer artwork request handlers can run on a worker.
private final class ArtworkTestBox:@unchecked Sendable {
    let value:MPMediaItemArtwork
    init(_ value:MPMediaItemArtwork) { self.value = value }
}
