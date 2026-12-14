import Foundation
import AVFoundation

struct PlaybackTrack: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let filename: String
    let title: String
    let artist: String
    let album: String
    let artwork: String?
    let sourceQuality: String
}

struct AudioObservation: Sendable {
    var observedAt = ProcessInfo.processInfo.systemUptime
    var elapsed = 0.0
    var duration = 0.0
    var playing = false
    var ended = false
    var sessionRate = 0.0
    var decoderRate = 0.0
    var mixerRate = 0.0
    var decoderChannels = 0
    var sessionChannels = 0
    var decoderRepresentation = "Not observed"
    var route = "Not observed"
    var routeTypes: [String] = []
    var rateRequestNote: String?
    var signalPath = LiveSignalPath()
}

/// Serialized control plane. AVFoundation schedules/decodes the file on its own workers.
/// Visualization runs independently of the playback graph.
actor AudioTransport {
    private var engine = AVAudioEngine()
    private var player = AVAudioPlayerNode()
    private var sourceInfo = SourceAudioInfo()
    private var file: AVAudioFile?
    private var offset: AVAudioFramePosition = 0
    private var generation: UInt64 = 0
    private var active = false
    private var ended = false
    private var playing = false
    private var attached = false
    private var configured = false
    private var rateRequestNote: String?
    private var nativeUSBRejection: String?
    private var graphPath = AudioGraphPath.unknown
    private var requestedRate: Double?
    private var requestedBuffer: TimeInterval?
    private var originalBuffer: TimeInterval?
    private var bufferRequestNote: String?
    private var settings = AudioSettings()
    private var equalizer: AVAudioUnitEQ?
    func setSettings(_ value:AudioSettings) { settings = value.validated }

    func load(_ track: PlaybackTrack, position: Double = 0, autoplay: Bool = true) throws -> AudioObservation {
        guard track.filename == URL(fileURLWithPath:track.filename).lastPathComponent,
              !track.filename.contains("\\"), track.filename != ".", track.filename != ".." else { throw CocoaError(.fileReadInvalidFileName) }
        let url = try LibraryPaths.directory("Music").appendingPathComponent(track.filename)
        return try open(url,position:position,autoplay:autoplay)
    }

    private func open(_ url: URL, position: Double, autoplay: Bool) throws -> AudioObservation {
        generation &+= 1; playing = false; ended = false
        player.stop(); engine.stop(); file = nil; sourceInfo = SourceAudioInfo()
        let source = try AVAudioFile(forReading:url)
        guard source.length > 0, source.processingFormat.channelCount > 0,
              source.processingFormat.sampleRate > 0 else { throw CocoaError(.fileReadCorruptFile) }
        if active { try AVAudioSession.sharedInstance().setActive(false); active = false }
        configured = false; rateRequestNote = nil; nativeUSBRejection = nil
        graphPath = .unknown; requestedRate = nil; requestedBuffer = nil; bufferRequestNote = nil
        sourceInfo = try SourceFormatInspector.inspect(source,url:url)
        file = source
        offset = Self.frame(position,rate:source.processingFormat.sampleRate,length:source.length)
        if autoplay { try resume() }
        return observation()
    }

    private func configureOutput(_ source:AVAudioFile) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback,mode:.default,options:[])
        rateRequestNote = nil
        bufferRequestNote = nil
        let nativeRate = sourceInfo.pcm?.sampleRate ?? source.processingFormat.sampleRate
        func routeRate() -> Double {
            settings.requestedRate(source: nativeRate, usb: session.currentRoute.outputs.contains { $0.portType == .usbAudio })
        }
        func requestRate(_ rate: Double) {
            requestedRate = rate
            do {
                try session.setPreferredSampleRate(rate)
                rateRequestNote = nil
            } catch {
                rateRequestNote = "iOS rejected the sample-rate request."
            }
        }
        let initialRate = routeRate()
        requestRate(initialRate)
        requestedBuffer = settings.buffer.duration
        if let requestedBuffer {
            if originalBuffer == nil {
                let preferred = session.preferredIOBufferDuration
                let effective = session.ioBufferDuration
                originalBuffer = preferred > 0 ? preferred : effective > 0 ? effective : 0.023
            }
            do { try session.setPreferredIOBufferDuration(requestedBuffer) }
            catch { bufferRequestNote = "iOS rejected the I/O buffer request." }
        } else if let originalBuffer {
            do {
                try session.setPreferredIOBufferDuration(originalBuffer)
                self.originalBuffer = nil
            } catch { bufferRequestNote = "iOS could not restore the previous I/O buffer preference." }
        }
        try session.setActive(true)
        active = true
        let activeRate = routeRate()
        if activeRate != initialRate { requestRate(activeRate) }
        // A fresh graph prevents an old main-mixer connection surviving a direct-path switch.
        engine = AVAudioEngine(); player = AVAudioPlayerNode(); attached = false
        let hardware = engine.outputNode.outputFormat(forBus:0)
        guard hardware.sampleRate > 0, hardware.channelCount > 0 else {
            throw NSError(domain:"Soundly.Audio",code:1,userInfo:[NSLocalizedDescriptionKey:"No active audio output format is available."])
        }
        if rateRequestNote == nil, session.sampleRate != activeRate {
            rateRequestNote = "The route activated at a different rate than requested."
        }
        if !attached { engine.attach(player); attached = true }
        equalizer = nil
        if settings.processing {
            let eq = AVAudioUnitEQ(numberOfBands:5)
            for i in 0..<5 {
                let band = eq.bands[i]; band.filterType = .parametric
                band.frequency = min(AudioSettings.frequencies[i],Float(source.processingFormat.sampleRate*0.45))
                band.bandwidth = 1; band.gain = settings.gains[i]; band.bypass = false
            }
            eq.globalGain = -6; engine.attach(eq)
            engine.connect(player,to:eq,format:source.processingFormat)
            engine.connect(eq,to:engine.mainMixerNode,format:source.processingFormat)
            engine.mainMixerNode.outputVolume = 1; player.volume = 1
            equalizer = eq; graphPath = .equalizer
        } else {
            graphPath = PCMGraph.connect(engine:engine,player:player,format:source.processingFormat,matchingOutput:settings.usesDirectPath ? hardware : nil)
        }
        configured = true
    }

    static func frame(_ seconds: Double, rate: Double, length: AVAudioFramePosition) -> AVAudioFramePosition {
        guard seconds.isFinite, rate.isFinite, rate > 0, length > 0 else { return 0 }
        let value = min(max(0,seconds * rate),Double(length - 1))
        return AVAudioFramePosition(value)
    }

    func resume() throws {
        guard let file, !playing else { return }
        if ended { offset = 0; ended = false }
        if !configured { try configureOutput(file) }
        else {
            let session = AVAudioSession.sharedInstance()
            try session.setActive(true); active = true
            let output = engine.outputNode.outputFormat(forBus:0)
            guard output.sampleRate > 0,output.channelCount > 0 else {
                throw NSError(domain:"Soundly.Audio",code:1,userInfo:[NSLocalizedDescriptionKey:"The audio output is unavailable. Select an output and try again."])
            }
            if graphPath == .direct,PCMGraph.path(source:file.processingFormat,output:output) != .direct {
                try session.setActive(false); active = false; configured = false
                try configureOutput(file)
            }
        }
        nativeUSBRejection = nil
        if settings.enforcesNativeUSB { try verifyNativeUSB() }
        try engine.start()
        if settings.enforcesNativeUSB {
            do { try verifyNativeUSB() }
            catch {
                engine.stop()
                throw error
            }
        }
        schedule()
        player.play(); playing = true
    }

    private func verifyNativeUSB() throws {
        let report = observation().signalPath
        if let rejection = AudioOutputPolicyError.rejection(for: report) { throw rejection }
    }

    func holdAfterPolicyRejection(_ rejection: AudioOutputPolicyError) {
        pause()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        active = false
        configured = false
        graphPath = .unknown
        nativeUSBRejection = rejection.localizedDescription
    }

    private func schedule() {
        guard let file else { return }
        generation &+= 1
        let token = generation
        let count = AVAudioFrameCount(min(file.length-offset,Int64(UInt32.max)))
        guard count > 0 else { ended = true; playing = false; return }
        let end = offset + Int64(count)
        player.scheduleSegment(file,startingFrame:offset,frameCount:count,at:nil,completionCallbackType:.dataPlayedBack) { [weak self] _ in
            // Completion notification, not a user render callback. Never mutate UI here.
            Task { await self?.finished(token:token,end:end) }
        }
    }

    private func finished(token:UInt64,end:AVAudioFramePosition) {
        guard token == generation, let file else { return }
        if end < file.length {
            generation &+= 1; player.stop(); offset = end; schedule(); player.play()
        } else { offset = file.length; ended = true; playing = false; engine.pause() }
    }

    func pause() {
        let position = observation().elapsed
        generation &+= 1
        player.stop(); engine.pause(); playing = false
        if let file { offset = Self.frame(position,rate:file.processingFormat.sampleRate,length:file.length) }
    }
    func interrupted() { pause(); active = false }
    func seek(_ seconds:Double) throws {
        guard let file else { return }
        let shouldPlay = playing
        generation &+= 1; player.stop(); playing = false; ended = false
        offset = Self.frame(seconds,rate:file.processingFormat.sampleRate,length:file.length)
        if shouldPlay { try resume() }
    }
    func stop() {
        generation &+= 1; player.stop(); engine.stop(); offset = 0; playing = false; ended = false
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
        active = false
        nativeUSBRejection = nil
    }
    func resetServices() {
        stop(); engine = AVAudioEngine(); player = AVAudioPlayerNode(); file = nil; sourceInfo = SourceAudioInfo(); attached = false; configured = false; graphPath = .unknown; requestedRate = nil; requestedBuffer = nil; originalBuffer = nil; bufferRequestNote = nil
    }
    func observation() -> AudioObservation {
        var value = AudioObservation()
        value.rateRequestNote = rateRequestNote
        value.signalPath.source = sourceInfo
        value.signalPath.nativeUSBRejection = nativeUSBRejection
        value.signalPath.graphPath = graphPath
        value.signalPath.requestedRate = requestedRate
        value.signalPath.requestedBuffer = requestedBuffer
        value.signalPath.bufferRequestNote = bufferRequestNote
        value.signalPath.snapshot.source = sourceInfo.pcm
        value.signalPath.snapshot.sourceIsLossless = sourceInfo.lossless
        value.playing = playing; value.ended = ended
        if let file {
            let format = file.processingFormat
            value.duration = Double(file.length)/format.sampleRate
            var frames = offset
            if playing, let time = player.lastRenderTime, let clock = player.playerTime(forNodeTime:time) { frames += max(0,clock.sampleTime) }
            value.elapsed = min(value.duration,Double(frames)/format.sampleRate)
            value.signalPath.snapshot.decoderOutput = SourceFormatInspector.pcm(format)
            value.decoderRate = format.sampleRate; value.decoderChannels = Int(format.channelCount)
            value.decoderRepresentation = "\(format.commonFormat == .pcmFormatFloat32 ? "Float32" : String(describing:format.commonFormat)) PCM"
            if configured {
                let mixerFormat = graphPath == .direct ? engine.outputNode.inputFormat(forBus:0) : engine.mainMixerNode.outputFormat(forBus:0)
                value.mixerRate = mixerFormat.sampleRate
                value.signalPath.snapshot.engineOutput = SourceFormatInspector.pcm(mixerFormat)
                if active {
                    value.signalPath.outputNodeInput = SourceFormatInspector.pcm(engine.outputNode.inputFormat(forBus:0))
                    value.signalPath.snapshot.deviceOutput = SourceFormatInspector.pcm(engine.outputNode.outputFormat(forBus:0))
                }
                value.signalPath.snapshot.engineGain = Double(player.volume) * (graphPath == .direct ? 1 : Double(engine.mainMixerNode.outputVolume))
                value.signalPath.snapshot.processing = settings.processing ? .applied : .bypassed
            }
        }
        if active {
            let session = AVAudioSession.sharedInstance()
            value.signalPath.snapshot.sessionIsActive = true
            value.signalPath.systemVolume = session.outputVolume
            value.signalPath.bufferDuration = session.ioBufferDuration
            value.signalPath.outputLatency = session.outputLatency
            value.sessionRate = session.sampleRate; value.sessionChannels = session.outputNumberOfChannels
            value.route = session.currentRoute.outputs.map(\.portName).joined(separator:", ")
            value.routeTypes = session.currentRoute.outputs.map { $0.portType.rawValue }
            value.signalPath.snapshot.sessionSampleRate = value.sessionRate
            value.signalPath.snapshot.sessionChannels = value.sessionChannels
            value.signalPath.snapshot.route = LiveSignalPath.route(value.routeTypes)
        }
        return value
    }
}

enum AudioOutputPolicyError: LocalizedError, Equatable {
    case usbRequired, sourceUnsupported, directPathUnavailable, formatChanged
    case rateMismatch(Double, Double, Double)

    static func rejection(for report: LiveSignalPath) -> Self? {
        let snapshot = report.snapshot
        guard snapshot.sessionIsActive, snapshot.route == .usbAudio else { return .usbRequired }
        guard snapshot.sourceIsLossless == true, let source = snapshot.source, let depth = source.bitDepth,
              (source.representation == .signedInteger && depth <= 24)
              || (source.representation == .floatingPoint && depth == 32) else {
            return .sourceUnsupported
        }
        guard let rate = snapshot.sessionSampleRate, let output = snapshot.deviceOutput,
              let decoder = snapshot.decoderOutput, let input = report.outputNodeInput else {
            return .directPathUnavailable
        }
        guard rate == source.sampleRate, output.sampleRate == source.sampleRate,
              decoder.sampleRate == source.sampleRate, input.sampleRate == source.sampleRate else {
            return .rateMismatch(source.sampleRate, rate, output.sampleRate)
        }
        guard report.graphPath == .direct, snapshot.processing == .bypassed, snapshot.engineGain == 1,
              snapshot.sessionChannels == source.channels, output.channels == source.channels,
              input.channels == source.channels, decoder.channels == source.channels else { return .directPathUnavailable }
        guard decoder == input, input == output, decoder.representation == .floatingPoint,
              decoder.bitDepth == 32 else { return .formatChanged }
        return nil
    }

    var errorDescription: String? {
        switch self {
        case .usbRequired:
            "Native USB playback is enabled. Connect a USB DAC or turn off the USB guard under Audio & Playback."
        case .sourceUnsupported:
            "The USB guard requires known lossless PCM that fits the engine’s 32-bit float decoder."
        case let .rateMismatch(source, session, interface):
            String(format: "USB rate mismatch. Source %.1f kHz · iOS session %.1f kHz · output interface %.1f kHz.",
                   source / 1000, session / 1000, interface / 1000)
        case .directPathUnavailable:
            "The USB guard requires matching channel counts, unity app gain and a direct playback path."
        case .formatChanged:
            "The USB guard detected different PCM formats at the decoder or the iOS output interface."
        }
    }
}

/// Shared by production playback and offline PCM regression tests.
enum PCMGraph {
    static func path(source:AVAudioFormat,output:AVAudioFormat?)->AudioGraphPath {
        guard let output, output.sampleRate > 0, output.channelCount > 0,
              source.sampleRate == output.sampleRate, source.channelCount == output.channelCount,
              source.commonFormat == .pcmFormatFloat32, output.commonFormat == source.commonFormat,
              source.isInterleaved == output.isInterleaved else { return .systemMixer }
        return .direct
    }
    @discardableResult
    static func connect(engine:AVAudioEngine,player:AVAudioPlayerNode,format:AVAudioFormat,matchingOutput:AVAudioFormat? = nil)->AudioGraphPath {
        let selected = path(source:format,output:matchingOutput)
        if selected == .direct { engine.connect(player,to:engine.outputNode,format:format) }
        else { engine.connect(player,to:engine.mainMixerNode,format:format); engine.mainMixerNode.outputVolume = 1 }
        player.volume = 1
        return selected
    }
}

enum AudioGraphPath: String, Sendable {
    case unknown, direct, systemMixer, equalizer
    var description:String {
        switch self {
        case .equalizer: "Player → EQ (−6 dB preamp) → main mixer → output"
        case .unknown: "Engine path not observed"
        case .direct: "AVAudioPlayerNode → output (main mixer bypassed)"
        case .systemMixer: "AVAudioPlayerNode → Apple main mixer → output"
        }
    }
}
