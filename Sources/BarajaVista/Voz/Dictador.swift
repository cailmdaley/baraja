import AVFoundation
import Foundation
import Observation
#if canImport(Speech)
import Speech
#endif

/// Optional on-device Spanish dictation for the draft answer box.
/// Never asks for permission until the player taps the microphone button.
@MainActor @Observable final class Dictador {
    private(set) var escuchando = false
    private(set) var aviso: String?
    #if canImport(Speech)
    @ObservationIgnored private var motor: AVAudioEngine?
    @ObservationIgnored private var pedido: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var tarea: SFSpeechRecognitionTask?
    @ObservationIgnored private var espera: Task<Void, Never>?
    #endif

    var disponible: Bool {
        #if canImport(Speech)
        SFSpeechRecognizer(locale: Locale(identifier: "es-ES")) != nil
        #else
        false
        #endif
    }

    func alterna(contexto: [String] = [], alTexto: @escaping (String) -> Void) {
        if escuchando { para() } else { empieza(contexto: contexto, alTexto: alTexto) }
    }

    func empieza(contexto: [String] = [], alTexto: @escaping (String) -> Void) {
        #if canImport(Speech)
        aviso = nil
        guard let rec = SFSpeechRecognizer(locale: Locale(identifier: "es-ES")), rec.isAvailable else {
            aviso = "Spanish speech recognition isn’t available right now."
            return
        }
        Task { [weak self] in
            guard let self else { return }
            let permisoVoz = await withCheckedContinuation { c in
                SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
            }
            guard permisoVoz else {
                self.aviso = "Allow Speech Recognition in Settings to speak answers."
                return
            }
            let permisoMic = await AVAudioApplication.requestRecordPermission()
            guard permisoMic else {
                self.aviso = "Allow Microphone access in Settings to speak answers."
                return
            }
            self.arranca(rec: rec, contexto: contexto, alTexto: alTexto)
        }
        #else
        aviso = "Speech recognition isn’t available on this device."
        #endif
    }

    #if canImport(Speech)
    private func arranca(rec: SFSpeechRecognizer, contexto: [String], alTexto: @escaping (String) -> Void) {
        para()
        #if os(iOS)
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try s.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            aviso = "Couldn’t start the microphone."
            return
        }
        #endif
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.taskHint = .dictation
        if rec.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        if !contexto.isEmpty { req.contextualStrings = contexto }

        let eng = AVAudioEngine()
        let entrada = eng.inputNode
        let formato = entrada.outputFormat(forBus: 0)
        guard formato.sampleRate > 0 else {
            aviso = "No microphone input found."
            #if os(iOS)
            Locutorio.descansa()
            #endif
            return
        }
        entrada.removeTap(onBus: 0)
        entrada.installTap(onBus: 0, bufferSize: 1024, format: formato) { buffer, _ in req.append(buffer) }
        eng.prepare()
        do { try eng.start() } catch {
            entrada.removeTap(onBus: 0)
            aviso = "Couldn’t start listening."
            #if os(iOS)
            Locutorio.descansa()
            #endif
            return
        }
        motor = eng; pedido = req; escuchando = true
        programaFin(segundos: 7)
        tarea = rec.recognitionTask(with: req) { [weak self] res, err in
            let texto = res?.bestTranscription.formattedString
            let final = res?.isFinal ?? false
            let fallo = err != nil
            Task { @MainActor [weak self] in
                guard let self, self.escuchando else { return }
                if let texto, !texto.isEmpty {
                    alTexto(texto)
                    self.programaFin(segundos: 1.8)
                }
                if final || fallo { self.para() }
            }
        }
    }

    private func programaFin(segundos: Double) {
        espera?.cancel()
        espera = Task { [weak self] in
            try? await Task.sleep(for: .seconds(segundos))
            guard !Task.isCancelled else { return }
            self?.para()
        }
    }
    #endif

    func para() {
        #if canImport(Speech)
        espera?.cancel(); espera = nil
        if let eng = motor {
            eng.inputNode.removeTap(onBus: 0)
            eng.stop()
        }
        pedido?.endAudio()
        tarea?.cancel()
        motor = nil; pedido = nil; tarea = nil
        if escuchando {
            escuchando = false
            #if os(iOS)
            Locutorio.descansa()
            #endif
        }
        #else
        escuchando = false
        #endif
    }
}
