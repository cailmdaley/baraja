import AVFoundation
import Baraja
import os

/// What is being said, and so which of the four readers says it. A word is always said by the same one.
public enum Papel: CaseIterable, Sendable {
    /// A single word or one of its forms.
    case palabra
    /// Whatever the rival says in a match, and its clues.
    case rival
    /// The proverb or the quotation on a card.
    case dicho
    /// The player's own sentences.
    case jugador
    /// What a card does, and how a match ended.
    case regla

    /// The name of the file in `Voces/voces/`.
    var lector: String {
        switch self {
        case .palabra: "lu1"
        case .rival: "tux2"
        case .dicho: "redondo2"
        case .jugador, .regla: "lola"
        }
    }
}

/// The voice of the game. Single words are played from recordings, so that every machine says them as they were checked; anything else is made on the spot;
/// and while neither is possible the system's best voice from Spain speaks.
///
/// `Voces/` in the bundle holds the recordings and the model. They aren't in the repository: see VOZ.md.
@MainActor final class Voz: NSObject, AVSpeechSynthesizerDelegate {
    private let locutorio = Locutorio()
    private let sistema = AVSpeechSynthesizer()

    override init() { super.init(); sistema.delegate = self }

    func di(_ s: String, _ quien: Papel) {
        sistema.stopSpeaking(at: .immediate)
        if locutorio.di(s, quien) { return }
        Locutorio.despierta()
        let u = AVSpeechUtterance(string: Lengua.hablado(s))
        u.voice = Self.mejor(); u.rate = 0.42
        sistema.speak(u)
    }
    func calla() { sistema.stopSpeaking(at: .immediate); locutorio.calla() }

    /// Premium, then enhanced, then Mónica. The small robotic voices claim the same quality as she does, so they are left out.
    private static func mejor() -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "es-ES" && !$0.identifier.contains("eloquence") && $0.voiceTraits.isEmpty }
            .max { $0.quality.rawValue < $1.quality.rawValue } ?? AVSpeechSynthesisVoice(language: "es-ES")
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { Locutorio.descansa() }
}

/// Recordings and sentences made on the spot, through one loudspeaker. Asking for another cuts the first off.
final class Locutorio: @unchecked Sendable {
    let altavoz = Altavoz()
    private let carpeta: URL?
    /// The file for each text that was recorded.
    private let dichos: [String: String]
    /// Sound is read and made here, one sentence at a time.
    private let cola = DispatchQueue(label: "baraja.voz", qos: .userInitiated)
    private struct Estado { var turno = 0, lista = false }
    private let estado = OSAllocatedUnfairLock(initialState: Estado())
    private var locutora: Locutora?

    init(_ carpeta: URL? = Locutorio.incluida) {
        self.carpeta = carpeta
        dichos = carpeta.flatMap { try? Data(contentsOf: $0.appendingPathComponent("dichos/indice.json")) }.flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        cola.async { [self] in
            guard let carpeta, let l = try? Locutora(modelo: carpeta.appendingPathComponent("modelo")), (try? l.pon(voz(.palabra))) != nil else { return }
            // The first sentence is the slowest, so one that nobody hears goes first.
            _ = try? l.di("Hola.") { _ in true }
            locutora = l; estado.withLock { $0.lista = true }
        }
    }

    static var incluida: URL? { Bundle.module.url(forResource: "Voces", withExtension: nil) }
    private func voz(_ p: Papel) -> URL { carpeta!.appendingPathComponent("voces/\(p.lector).voz") }
    /// Whether sentences can already be made here.
    var lista: Bool { estado.withLock { $0.lista } }

    /// Says it, and silences whatever was being said. False when it can't, and another voice must.
    func di(_ s: String, _ quien: Papel) -> Bool {
        let yo = silencia()
        let grabado = dichos[Lengua.hablado(s)].map { carpeta!.appendingPathComponent("dichos/\($0)") }
        guard grabado != nil || lista else { descansa(tras: yo); return false }
        cola.async { [self] in
            // Nothing of an old sentence may follow the beginning of a new one.
            func suma(_ x: [Float]) -> Bool { estado.withLock { e in if e.turno == yo { altavoz.suma(x) }; return e.turno == yo } }
            guard suma([]) else { return }
            // Waking the sound system can take a moment, so it is done here and not on the screen's time.
            Self.despierta(); try? altavoz.enciende()
            if let grabado { _ = (try? Self.lee(grabado)).map(suma) } else {
                try? locutora!.pon(voz(quien)); _ = try? locutora!.di(Lengua.hablado(s), sigue: suma)
            }
            descansa(tras: yo)
        }
        return true
    }
    func calla() { let yo = silencia(); cola.async { [self] in descansa(tras: yo) } }
    /// Silences whatever is being said. Returns the turn that begins with the silence; whoever takes it sees that the sound system rests afterwards.
    private func silencia() -> Int {
        let yo = estado.withLock { $0.turno += 1; return $0.turno }
        altavoz.corta()
        return yo
    }
    /// The sound system rests a second after the last word, unless something else is said meanwhile.
    private func descansa(tras yo: Int) {
        cola.asyncAfter(deadline: .now() + altavoz.queda + 1) { [self] in
            guard estado.withLock({ $0.turno == yo }) else { return }
            altavoz.apaga(); Self.descansa()
        }
    }

    /// Heard with the ring switch off, over whatever music is playing.
    static func despierta() {
        #if os(iOS)
        let a = AVAudioSession.sharedInstance()
        try? a.setCategory(.playback, mode: .spokenAudio, options: .duckOthers); try? a.setActive(true)
        #endif
    }
    /// Gives other apps' music its volume back.
    static func descansa() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    static func lee(_ u: URL) throws -> [Float] {
        let f = try AVAudioFile(forReading: u), b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length))!
        try f.read(into: b)
        return Array(UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)))
    }
}
