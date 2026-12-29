import CoreML
import Foundation

/// Kyutai's pocket-tts on Core ML: Spanish text in, 24 kHz sound out, a third of a second at a time.
///
/// A transformer reads the voice, then the text, then its own output, one step at a time. Each step gives a
/// vector from which a small network draws the next 80 ms of sound, still coded; a decoder turns four of those into samples.
/// One sentence at a time: call it from a single queue.
public final class Locutora {
    public static let frecuencia = 24_000.0
    static let capas = 6, cabezas = 16, ancho = 64, memoria = 1000
    /// Coded frames the decoder takes at once, and the samples in each.
    static let trozo = 4, muestras = 1920
    /// The model carries on from its own sound. Given two frames of silence to carry on from, it doesn't start in the middle of a word.
    static let callados = 2
    /// Samples kept before the voice is heard, for the soft beginning of an s or an m.
    static let aliento = 1440

    private let paso: MLModel, cabeza: MLModel, decodifica: MLModel
    private let retazos: Retazos
    private let tabla: Data, inicio: [Float], silencio: [Float]
    private let estado: MLState
    /// Steps of memory the voice takes. The text and the sound come after it and are overwritten by the next sentence.
    private var voz = 0
    /// Who is speaking: the name of the voice's file.
    private var lector = ""
    /// The seeds of what comes out badly with its own, by reader and text. `herramientas/voz/semillas.py` finds them.
    private static let semillas = Dictionary(uniqueKeysWithValues: try! String(contentsOf: Bundle.module.url(forResource: "Voces", withExtension: nil)!.appendingPathComponent("semillas.tsv"), encoding: .utf8)
        .split(separator: "\n").map { l in let i = l.lastIndex(of: "\t")!; return (String(l[..<i]), UInt64(l[l.index(after: i)...])!) })
    private let latente = try! MLMultiArray(shape: [1, 1, 32], dataType: .float32), condicion = try! MLMultiArray(shape: [1, 1, 1024], dataType: .float32)
    private let ruido = try! MLMultiArray(shape: [1, 32], dataType: .float32), cuatro = try! MLMultiArray(shape: [1, 4, 32], dataType: .float32)
    private let usa = try! MLMultiArray(shape: [1], dataType: .float32), lugar = try! MLMultiArray(shape: [1], dataType: .int32)

    /// `modelo` holds the Core ML files. Before it can speak it needs a voice: `pon`.
    public init(modelo: URL, unidades: MLComputeUnits = .cpuOnly) throws {
        let c = MLModelConfiguration(); c.computeUnits = unidades
        paso = try MLModel(contentsOf: modelo.appendingPathComponent("flow_lm_step.mlmodelc"), configuration: c)
        cabeza = try MLModel(contentsOf: modelo.appendingPathComponent("flow_head.mlmodelc"), configuration: c)
        decodifica = try MLModel(contentsOf: modelo.appendingPathComponent("mimi_decoder.mlmodelc"), configuration: c)
        retazos = try Retazos(modelo.appendingPathComponent("tokenizer.json"))
        tabla = try Data(contentsOf: modelo.appendingPathComponent("text_table.f16"), options: .alwaysMapped)
        inicio = try Data(contentsOf: modelo.appendingPathComponent("bos_emb.f32")).withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        silencio = try Data(contentsOf: modelo.appendingPathComponent("silencio.f32")).withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        estado = paso.makeState()
    }

    // MARK: voices

    /// The memory a voice leaves in the transformer: for each layer its keys and then its values, 16-bit, one row per step and head.
    private func memoria(_ hace: (UnsafeMutablePointer<Float16>, _ salto: Int, _ paso: Int, _ k: Int) -> Void) {
        for l in 0..<Self.capas { for (j, n) in ["k\(l)", "v\(l)"].enumerated() {
            estado.withMultiArray(for: n) { a in
                hace(a.dataPointer.assumingMemoryBound(to: Float16.self), a.strides[1].intValue, a.strides[2].intValue, l * 2 + j)
            }
        } }
    }
    /// Gives it a voice made by `guardaVoz`: three megabytes copied over the voice it had.
    public func pon(_ u: URL) throws {
        let d = try Data(contentsOf: u, options: .alwaysMapped)
        lector = u.deletingPathExtension().lastPathComponent
        voz = d.count / (Self.capas * 2 * Self.cabezas * Self.ancho * 2)
        let n = voz
        d.withUnsafeBytes { b in
            let v = b.bindMemory(to: Float16.self).baseAddress!
            memoria { p, salto, paso, k in
                for h in 0..<Self.cabezas { for t in 0..<n { (p + h * salto + t * paso).update(from: v + ((k * Self.cabezas + h) * n + t) * Self.ancho, count: Self.ancho) } }
            }
        }
    }
    /// Reads a voice given as the encoder's vectors, 1024 16-bit numbers for each 80 ms of recording, and writes what it leaves in memory.
    public func guardaVoz(_ vectores: Data, en u: URL) throws {
        let x = vectores.withUnsafeBytes { Array($0.bindMemory(to: Float16.self)) }
        for t in 0..<x.count / 1024 { _ = try avanza(t) { c in for i in 0..<1024 { c[i] = Float(x[t * 1024 + i]) } } }
        voz = x.count / 1024
        let n = voz
        var d = [Float16](repeating: 0, count: Self.capas * 2 * Self.cabezas * n * Self.ancho)
        d.withUnsafeMutableBufferPointer { v in
            memoria { p, salto, paso, k in
                for h in 0..<Self.cabezas { for t in 0..<n { (v.baseAddress! + ((k * Self.cabezas + h) * n + t) * Self.ancho).update(from: p + h * salto + t * paso, count: Self.ancho) } }
            }
        }
        try d.withUnsafeBytes { Data($0) }.write(to: u)
    }

    // MARK: speech

    private func corre(_ m: MLModel, _ e: [String: MLMultiArray], _ s: MLState? = nil) throws -> MLFeatureProvider {
        let p = try MLDictionaryFeatureProvider(dictionary: e)
        return try s.map { try m.prediction(from: p, using: $0) } ?? m.prediction(from: p)
    }
    /// One step with a vector of text or voice.
    private func avanza(_ t: Int, _ pon: (UnsafeMutablePointer<Float>) -> Void) throws -> MLFeatureProvider {
        pon(condicion.dataPointer.assumingMemoryBound(to: Float.self)); usa[0] = 1; lugar[0] = NSNumber(value: t)
        return try corre(paso, ["latent": latente, "cond": condicion, "use_cond": usa, "pos": lugar], estado)
    }

    /// Says it, handing over the sound as it is made. `sigue` returns false to stop. The same seed says it the same way. Without one
    /// it takes the table's, or else the text is the seed, so the same sentence always sounds the same.
    /// Returns whether it came to an end by itself.
    @discardableResult public func di(_ texto: String, semilla: UInt64? = nil, temperatura: Float = 0.7, sigue: ([Float]) -> Bool) throws -> Bool {
        var azar = Azar(s: semilla ?? Self.semillas["\(lector)\t\(texto)"] ?? texto.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }), entera = true
        for frase in retazos.frases(texto) {
            let r = try dice(frase, &azar, temperatura.squareRoot(), sigue)
            if r == nil { return false }
            entera = entera && r!
        }
        return entera
    }

    /// nil when it was told to stop.
    private func dice(_ f: Retazos.Frase, _ azar: inout Azar, _ desvio: Float, _ sigue: ([Float]) -> Bool) throws -> Bool? {
        var t = voz
        try tabla.withUnsafeBytes { b in
            let filas = b.bindMemory(to: Float16.self)
            for i in f.retazos { _ = try avanza(t) { c in for k in 0..<1024 { c[k] = Float(filas[i * 1024 + k]) } }; t += 1 }
        }
        let boca = decodifica.makeState(), l = latente.dataPointer.assumingMemoryBound(to: Float.self), r = ruido.dataPointer.assumingMemoryBound(to: Float.self)
        let q = cuatro.dataPointer.assumingMemoryBound(to: Float.self)
        for i in 0..<32 { l[i] = inicio[i] }
        usa[0] = 0
        // The text sets the most it can last; past that something has gone wrong.
        let tope = min(Self.memoria - t, Int((Double(f.retazos.count) / 3 + 2) * 12.5))
        // `fin` is the frame where it stops, `marca` where the model says the text is over, `voz0` where the voice is first heard.
        var fin = Int.max, marca = [Int](), voz0 = Int.max, n = 0, antes = [Float]()
        while n < min(fin, tope) || n % Self.trozo != 0 {
            lugar[0] = NSNumber(value: min(t + n, Self.memoria - 1))
            let s = try corre(paso, ["latent": latente, "cond": condicion, "use_cond": usa, "pos": lugar], estado)
            if s.featureValue(for: "eos_logit")!.multiArrayValue![0].floatValue > -4 { marca.append(n) }
            if n < Self.callados { for i in 0..<32 { l[i] = silencio[i] } } else {
                for i in 0..<32 { r[i] = azar.normal() * desvio }
                let x = try corre(cabeza, ["c": s.featureValue(for: "hidden")!.multiArrayValue!, "x": ruido]).featureValue(for: "latent")!.multiArrayValue!
                l.update(from: x.dataPointer.assumingMemoryBound(to: Float.self), count: 32)
            }
            (q + n % Self.trozo * 32).update(from: l, count: 32)
            n += 1
            // The end counts only once something has been heard: now and then the model gives up on a word before saying it.
            if fin == .max, voz0 != .max, let m = marca.first(where: { $0 > voz0 }) { fin = max(m + f.cola, n) }
            guard n % Self.trozo == 0 else { continue }
            lugar[0] = NSNumber(value: (n - Self.trozo) * 16)
            let a = try corre(decodifica, ["latent": cuatro, "pos": lugar], boca).featureValue(for: "audio")!.multiArrayValue!
            var x = Array(UnsafeBufferPointer(start: a.dataPointer.assumingMemoryBound(to: Float.self), count: Self.trozo * Self.muestras))
            if voz0 == .max {
                // The model breathes in for half a second. That isn't worth waiting for: the sound begins just before the voice does.
                x = antes + x
                guard let k = x.firstIndex(where: { abs($0) > 0.012 }) else { antes = x.suffix(Self.aliento); continue }
                voz0 = n - (x.count - k) / Self.muestras - 1
                x.removeFirst(max(0, k - Self.aliento))
                if let m = marca.first(where: { $0 > voz0 }) { fin = max(m + f.cola, n) }
            }
            x.removeLast(min(x.count, max(0, n - min(fin, tope)) * Self.muestras))
            if !sigue(x) { return nil }
        }
        return fin != .max
    }
}

/// Repeatable chance.
struct Azar {
    var s: UInt64
    mutating func uniforme() -> Float {
        s &+= 0x9E37_79B9_7F4A_7C15
        var z = s; z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9; z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Float((z ^ (z >> 31)) >> 40) / Float(1 << 24)
    }
    mutating func normal() -> Float { (-2 * log(1 - uniforme())).squareRoot() * cos(2 * .pi * uniforme()) }
}

/// Text into the numbered pieces of words the model reads (SentencePiece's unigram model: the likeliest way to cut the text).
struct Retazos {
    struct Frase { var retazos: [Int]; /* frames of sound after the end, so the last word isn't cut */ var cola: Int }
    private var piezas: [String: (Int, Float)] = [:]
    private let larga: Int

    init(_ u: URL) throws {
        let j = try JSONSerialization.jsonObject(with: Data(contentsOf: u)) as! [String: Any]
        for (i, p) in (j["vocab"] as! [[Any]]).enumerated() { piezas[p[0] as! String] = (i, (p[1] as! NSNumber).floatValue) }
        larga = piezas.keys.map(\.count).max()!
    }

    func corta(_ s: String) -> [Int] {
        let c = Array("▁" + s.split(separator: " ").joined(separator: "▁"))
        var mejor = [Float](repeating: -.infinity, count: c.count + 1), de = [(Int, [Int])](repeating: (0, []), count: c.count + 1)
        mejor[0] = 0
        for i in 0..<c.count {
            for n in 1...min(larga, c.count - i) {
                if let (id, p) = piezas[String(c[i..<i + n])], mejor[i] + p > mejor[i + n] { mejor[i + n] = mejor[i] + p; de[i + n] = (i, [id]) }
            }
            // A letter the model has no piece for goes in as its bytes.
            if mejor[i + 1] == -.infinity { mejor[i + 1] = mejor[i] - 20; de[i + 1] = (i, String(c[i]).utf8.map { piezas[String(format: "<0x%02X>", $0)]!.0 }) }
        }
        var r: [Int] = [], i = c.count
        while i > 0 { r = de[i].1 + r; i = de[i].0 }
        return r
    }

    /// Sentences, joined while they stay short enough to be said in one go.
    func frases(_ s: String) -> [Frase] {
        var r: [String] = [], x = ""
        // The model reads an opening ¡ as a syllable: "¡Milagro!" comes out as "va milagro".
        for c in s where c != "¡" { x.append(c); if ".!?…".contains(c) { r.append(x); x = "" } }
        r.append(x)
        r = r.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains(where: \.isLetter) }
        // A sentence too long for one go is cut at its commas.
        r = r.flatMap { f -> [String] in
            guard corta(f).count > 50 else { return [f] }
            return f.replacingOccurrences(of: "([,;:]) ", with: "$1\u{0}", options: .regularExpression).split(separator: "\u{0}").map(String.init)
        }
        var juntas: [String] = []
        for f in r { if let u = juntas.last, corta(u + " " + f).count <= 50 { juntas[juntas.count - 1] = u + " " + f } else { juntas.append(f) } }
        return juntas.map { f in
            var f = f.prefix(1).uppercased() + f.dropFirst()
            if f.last!.isLetter || f.last!.isNumber { f += "." }
            return Frase(retazos: corta(f), cola: f.split(separator: " ").count <= 4 ? 5 : 3)
        }
    }
}
