import RNNoiseC
import Foundation

/// Frame engine: ring-buffers arbitrary block sizes into RNNoise's 480-sample
/// frames, applies the NoiseGate, and mirrors the extension worklet's
/// priming/underrun passthrough behavior.
public final class NoiseProcessor {
    public static let frameSize = 480
    private static let scaleUp: Float = 32768
    private static let scaleDown: Float = 1.0 / 32768
    private static let metricsEveryNFrames = 8

    private let state: OpaquePointer
    private var gate = NoiseGate()
    private let inRing = FloatRingBuffer(capacityPowerOfTwo: 8192)
    private let outRing = FloatRingBuffer(capacityPowerOfTwo: 8192)
    private var rawFrame = [Float](repeating: 0, count: frameSize)
    private var rnIn = [Float](repeating: 0, count: frameSize)
    private var rnOut = [Float](repeating: 0, count: frameSize)
    private var frameCount = 0

    /// Set from the UI thread; torn reads are benign (bool/float).
    public var enabled = true
    public var strength: Float {
        get { gate.strength }
        set { gate.strength = newValue }
    }
    public var onMetrics: ((AudioMetrics) -> Void)?

    public init?() {
        guard let st = rnnoise_create(nil) else { return nil }
        state = st
    }

    deinit { rnnoise_destroy(state) }

    public func process(_ input: UnsafePointer<Float>, _ output: UnsafeMutablePointer<Float>, frames: Int) {
        guard enabled else {
            output.update(from: input, count: frames)
            return
        }
        inRing.write(input, count: frames)
        while inRing.availableToRead >= Self.frameSize {
            inRing.read(into: &rawFrame, count: Self.frameSize)
            for i in 0..<Self.frameSize { rnIn[i] = rawFrame[i] * Self.scaleUp }
            let vad = rnnoise_process_frame(state, &rnOut, &rnIn)
            let gain = gate.update(vad: vad)
            for i in 0..<Self.frameSize { rnOut[i] = rnOut[i] * Self.scaleDown * gain }
            outRing.write(rnOut, count: Self.frameSize)
            frameCount += 1
            if frameCount % Self.metricsEveryNFrames == 0, let cb = onMetrics {
                cb(Self.metrics(input: rawFrame, output: rnOut, vad: gate.vadSmoothed))
            }
        }
        if !outRing.read(into: output, count: frames) {
            // Priming/underrun: never break the stream — pass raw input.
            output.update(from: input, count: frames)
        }
    }

    static func metrics(input: [Float], output: [Float], vad: Float) -> AudioMetrics {
        func rmsDB(_ x: [Float]) -> Float {
            let mean = x.reduce(0) { $0 + $1 * $1 } / Float(x.count)
            let rms = mean.squareRoot()
            return rms > 0 ? 20 * log10(rms) : -96
        }
        let inDB = rmsDB(input)
        let outDB = rmsDB(output)
        return AudioMetrics(inputDB: inDB, outputDB: outDB,
                            reductionDB: max(0, inDB - outDB), vad: vad)
    }
}
