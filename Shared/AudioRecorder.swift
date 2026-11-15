import AVFoundation

/// Graba el micrófono con AVAudioEngine a un archivo .m4a (AAC, liviano para subir).
///
/// En iPhone el motor queda encendido durante toda la sesión (eso mantiene viva la app en
/// segundo plano) y solo se escribe a disco entre `beginRecording()` y `endRecording()`.
/// En Mac el motor se enciende y apaga en cada dictado.
final class AudioRecorder {
    struct Recording {
        let url: URL
        let duration: TimeInterval
        /// Segundos en los que el volumen superó el umbral de voz (el resto es silencio o ruido bajo).
        let voicedDuration: TimeInterval
    }

    /// Volumen (dBFS) por encima del cual consideramos que hay voz. Hablar normal ronda -30 a -15 dBFS;
    /// una habitación en silencio, -60 o menos.
    static let voiceThresholdDB: Float = -42

    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var framesWritten: AVAudioFramePosition = 0
    private var voicedFrames: AVAudioFramePosition = 0
    private var sampleRate: Double = 0
    private var configObserver: NSObjectProtocol?

    private(set) var isEngineRunning = false

    /// Volumen de cada bloque de audio (0 = silencio, 1 = voz fuerte), para dibujar las ondas.
    /// Se llama desde el hilo de audio, unas 12 veces por segundo.
    var onLevel: ((Float) -> Void)?

    init() {
        // Si cambia la ruta de audio (p. ej. se conectan AirPods), el motor se detiene: lo reiniciamos.
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            guard let self, self.isEngineRunning else { return }
            self.isEngineRunning = false
            self.engine.inputNode.removeTap(onBus: 0)
            try? self.startEngine()
        }
    }

    deinit {
        if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
    }

    func startEngine() throws {
        guard !isEngineRunning else { return }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw DictationError.microphoneUnavailable
        }
        sampleRate = format.sampleRate
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
            self?.write(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw DictationError.microphoneUnavailable
        }
        isEngineRunning = true
    }

    func stopEngine() {
        guard isEngineRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isEngineRunning = false
        lock.withLock { file = nil }
    }

    func beginRecording() throws {
        let format = engine.inputNode.outputFormat(forBus: 0)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("dicta-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVEncoderBitRateKey: 64_000,
        ]
        let newFile = try AVAudioFile(
            forWriting: url, settings: settings,
            commonFormat: format.commonFormat, interleaved: format.isInterleaved
        )
        lock.withLock {
            file = newFile
            framesWritten = 0
            voicedFrames = 0
        }
    }

    /// Cierra el archivo y devuelve la grabación (o nil si no se estaba grabando).
    func endRecording() -> Recording? {
        let (finished, frames, voiced) = lock.withLock { () -> (AVAudioFile?, AVAudioFramePosition, AVAudioFramePosition) in
            let current = (file, framesWritten, voicedFrames)
            file = nil
            return current
        }
        guard let finished else { return nil }
        let url = finished.url
        if #available(iOS 18.0, macOS 15.0, *) { finished.close() }
        let duration = sampleRate > 0 ? Double(frames) / sampleRate : 0
        let voicedDuration = sampleRate > 0 ? Double(voiced) / sampleRate : 0
        return Recording(url: url, duration: duration, voicedDuration: voicedDuration)
    }

    private func write(_ buffer: AVAudioPCMBuffer) {
        let db = Self.levelDB(of: buffer)
        let isVoiced = db > Self.voiceThresholdDB
        onLevel?(Self.normalizedLevel(db))
        lock.withLock {
            guard let file else { return }
            do {
                try file.write(from: buffer)
                framesWritten += AVAudioFramePosition(buffer.frameLength)
                if isVoiced { voicedFrames += AVAudioFramePosition(buffer.frameLength) }
            } catch {
                self.file = nil
            }
        }
    }

    /// Pasa de dBFS a 0…1: -55 dB (silencio) → 0, -15 dB (voz fuerte) → 1.
    private static func normalizedLevel(_ db: Float) -> Float {
        min(max((db + 55) / 40, 0), 1)
    }

    /// Volumen RMS del primer canal, en dBFS.
    private static func levelDB(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else {
            // Formato no flotante: no podemos medir, así que no descartamos nada.
            return 0
        }
        let count = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<count { sum += samples[i] * samples[i] }
        let rms = (sum / Float(count)).squareRoot()
        return 20 * log10(max(rms, 1e-9))
    }
}
