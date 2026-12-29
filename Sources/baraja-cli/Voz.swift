import AVFoundation
import Baraja
import BarajaVista
import CoreML
import Foundation

/// The orders about the voice. None of them plays sound: they write files.
func ordenVoz(_ que: [String], _ op: [String: String]) throws {
    let modelo = URL(fileURLWithPath: op["--modelo"] ?? "Sources/BarajaVista/Voces/modelo")
    let unidades: MLComputeUnits = ["cpu": .cpuOnly, "ane": .cpuAndNeuralEngine, "gpu": .cpuAndGPU, "todo": .all][op["--unidades"] ?? "cpu"]!
    switch que.first {
    case "vectores":
        try Locutora(modelo: modelo).guardaVoz(Data(contentsOf: URL(fileURLWithPath: que[1])), en: URL(fileURLWithPath: op["-o"]!))
    case "lineas":
        // One sentence per line of a file, each to its own WAV.
        let t0 = Date(), l = try Locutora(modelo: modelo, unidades: unidades)
        let t1 = Date(); try l.pon(URL(fileURLWithPath: op["--voz"]!))
        print(String(format: "load %.2f s, voice %.1f ms", t1.timeIntervalSince(t0), Date().timeIntervalSince(t1) * 1000))
        for (i, s) in try String(contentsOfFile: que[1], encoding: .utf8).split(separator: "\n").enumerated() {
            let t = Date(); var x: [Float] = [], primero = 0.0
            let bien = try l.di(Lengua.hablado(String(s)), semilla: op["--semilla"].flatMap(UInt64.init), temperatura: Float(op["--temperatura"] ?? "0.7")!) { if x.isEmpty { primero = Date().timeIntervalSince(t) }; x += $0; return true }
            let d = Date().timeIntervalSince(t), largo = Double(x.count) / Locutora.frecuencia
            print(String(format: "%2d first %3.0f ms  %.2f s of sound, %.1f times faster than speech%@  ", i, primero * 1000, largo, largo / d, bien ? "" : "  NO END") + s)
            try escribe(x, URL(fileURLWithPath: op["-o"]!).appendingPathComponent(String(format: "%02d.wav", i)))
        }
    case "palabras": print(try palabras().joined(separator: "\n"))
    case "graba":
        // Every word to a recording, and the index that finds them.
        let l = try Locutora(modelo: modelo, unidades: unidades), d = URL(fileURLWithPath: op["-o"]!); try l.pon(URL(fileURLWithPath: op["--voz"]!))
        var indice: [String: String] = [:]
        for (i, s) in try palabras().enumerated() {
            var x: [Float] = []; try l.di(s) { x += $0; return true }
            indice[s] = String(format: "%03d.m4a", i); try escribe(x, d.appendingPathComponent(indice[s]!))
        }
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .prettyPrinted]
        try e.encode(indice).write(to: d.appendingPathComponent("indice.json"))
    default: throw Fallo("voz vectores | lineas | palabras | graba")
    }
}
/// Everything said as a word: each card's name, with its article, and its forms.
func palabras() throws -> [String] {
    Set(try Coleccion().cartas.flatMap { [$0.palabra, $0.lema] + $0.formas.map { $0.replacingOccurrences(of: "…", with: "") } }.map(Lengua.hablado)).sorted()
}

/// Mono sound to a file: WAV, or AAC at 32 kbit/s when the name ends in m4a.
func escribe(_ x: [Float], _ u: URL) throws {
    try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
    let f = AVAudioFormat(standardFormatWithSampleRate: Locutora.frecuencia, channels: 1)!
    let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(x.count))!
    b.frameLength = b.frameCapacity; b.floatChannelData![0].update(from: x, count: x.count)
    let aac = u.pathExtension == "m4a"
    try AVAudioFile(forWriting: u, settings: [AVFormatIDKey: aac ? kAudioFormatMPEG4AAC : kAudioFormatLinearPCM, AVSampleRateKey: Locutora.frecuencia, AVNumberOfChannelsKey: 1].merging(aac ? [AVEncoderBitRateKey: 32_000] : [AVLinearPCMBitDepthKey: 16]) { $1 }).write(from: b)
}
