import HUSHCore

private func makeBlock(_ n: Int, seed: inout UInt64) -> [Float] {
    // xorshift noise, deterministic
    (0..<n).map { _ in
        seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
        return (Float(seed % 20000) / 10000.0 - 1.0) * 0.1
    }
}

private func runBlock(_ p: NoiseProcessor, _ input: [Float]) -> [Float] {
    var output = [Float](repeating: 0, count: input.count)
    input.withUnsafeBufferPointer { inPtr in
        output.withUnsafeMutableBufferPointer { outPtr in
            p.process(inPtr.baseAddress!, outPtr.baseAddress!, frames: input.count)
        }
    }
    return output
}

let noiseProcessorTests: [TestCase] = [
    ("NoiseProcessor.disabledIsBitExactPassthrough", {
        guard let p = NoiseProcessor() else { throw TestFailure(message: "init failed", file: #filePath, line: #line) }
        p.enabled = false
        var seed: UInt64 = 42
        let input = makeBlock(1024, seed: &seed)
        let output = runBlock(p, input)
        try expectEqual(output, input)
    }),
    ("NoiseProcessor.primingPassthroughBeforeFirstFrame", {
        // First 128-sample block: ring has <480 samples → raw passthrough.
        guard let p = NoiseProcessor() else { throw TestFailure(message: "init failed", file: #filePath, line: #line) }
        var seed: UInt64 = 7
        let input = makeBlock(128, seed: &seed)
        let output = runBlock(p, input)
        try expectEqual(output, input)
    }),
    ("NoiseProcessor.whiteNoiseIsReducedAtStrength75", {
        guard let p = NoiseProcessor() else { throw TestFailure(message: "init failed", file: #filePath, line: #line) }
        p.strength = 75
        var seed: UInt64 = 1234
        var inEnergy: Float = 0, outEnergy: Float = 0, counted = 0
        for block in 0..<200 { // 200 × 480 = 2 s of noise
            let input = makeBlock(480, seed: &seed)
            let output = runBlock(p, input)
            if block >= 100 { // ignore priming/converge region
                inEnergy += input.reduce(0) { $0 + $1 * $1 }
                outEnergy += output.reduce(0) { $0 + $1 * $1 }
                counted += 1
            }
        }
        try expect(counted > 0)
        // ≥ 6 dB reduction → output energy < 1/4 input energy
        try expect(outEnergy < inEnergy / 4,
                   "expected ≥6 dB reduction on steady noise, got in=\(inEnergy) out=\(outEnergy)")
    }),
    ("NoiseProcessor.metricsEmittedEvery8Frames", {
        guard let p = NoiseProcessor() else { throw TestFailure(message: "init failed", file: #filePath, line: #line) }
        var metricsCount = 0
        p.onMetrics = { _ in metricsCount += 1 }
        var seed: UInt64 = 99
        for _ in 0..<16 { // 16 frames → 2 metric callbacks
            _ = runBlock(p, makeBlock(480, seed: &seed))
        }
        try expectEqual(metricsCount, 2)
    }),
]
