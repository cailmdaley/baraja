import AVFoundation
import os

/// Mono sound at 24 kHz handed over piece by piece and played without gaps. What is being said can be cut at any moment:
/// it fades in a hundredth of a second, so there is no click.
final class Altavoz: @unchecked Sendable {
    private struct Cinta { var x: [Float] = [], i = 0 }
    private let cinta = OSAllocatedUnfairLock(initialState: Cinta())
    private let motor = AVAudioEngine()
    static let desvanece = 240

    init() {
        let f = AVAudioFormat(standardFormatWithSampleRate: Locutora.frecuencia, channels: 1)!
        let cinta = cinta
        let fuente = AVAudioSourceNode(format: f) { callado, _, n, salida in
            let p = UnsafeMutableAudioBufferListPointer(salida)[0].mData!.assumingMemoryBound(to: Float.self)
            let sono = cinta.withLockUnchecked { c in
                let k = min(Int(n), c.x.count - c.i)
                for j in 0..<k { p[j] = c.x[c.i + j] }
                for j in k..<Int(n) { p[j] = 0 }
                c.i += k
                return k > 0
            }
            callado.pointee = ObjCBool(!sono)
            return noErr
        }
        motor.attach(fuente); motor.connect(fuente, to: motor.mainMixerNode, format: f)
        // Headphones, or another app taking the microphone, stop the engine in the middle of a word: it goes on where it was.
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor, queue: nil) { [weak self] _ in
            guard let self, self.queda > 0 else { return }
            DispatchQueue.global(qos: .userInitiated).async { try? self.enciende() }
        }
    }

    /// Stops what is being said.
    func corta() {
        cinta.withLock { c in
            var fin = Array(c.x[c.i..<min(c.i + Self.desvanece, c.x.count)])
            for j in fin.indices { fin[j] *= 1 - Float(j + 1) / Float(fin.count) }
            c.x = fin; c.i = 0
        }
    }
    func suma(_ x: [Float]) { cinta.withLock { $0.x += x } }
    /// Seconds still to be heard.
    var queda: Double { cinta.withLock { Double($0.x.count - $0.i) / Locutora.frecuencia } }

    /// The engine runs only while there is something to say.
    var encendido: Bool { motor.isRunning }
    func enciende() throws { if !motor.isRunning { try motor.start() } }
    func apaga() { motor.stop() }

    /// For the tests: the engine renders into memory, never to the speakers.
    func enMemoria() throws { try motor.enableManualRenderingMode(.offline, format: motor.mainMixerNode.outputFormat(forBus: 0), maximumFrameCount: 4096) }
    func graba(_ n: Int) throws -> [Float] {
        let b = AVAudioPCMBuffer(pcmFormat: motor.manualRenderingFormat, frameCapacity: 512)!
        var r: [Float] = []
        while r.count < n { _ = try motor.renderOffline(512, to: b); r += UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength)) }
        return r
    }
    var frecuenciaEnMemoria: Double { motor.manualRenderingFormat.sampleRate }
}
