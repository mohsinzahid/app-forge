import HUSHCore

let noiseGateTests: [TestCase] = [
    ("NoiseGate.strengthBelow30NeverGates", {
        var gate = NoiseGate()
        gate.strength = 29
        for _ in 0..<100 { _ = gate.update(vad: 0) }
        try expectEqual(gate.gateGain, 1.0)
        gate.strength = 0
        for _ in 0..<100 { _ = gate.update(vad: 0) }
        try expectEqual(gate.gateGain, 1.0)
    }),
    ("NoiseGate.vadSmoothingAsymmetry", {
        var gate = NoiseGate()
        _ = gate.update(vad: 1.0) // rising: 0*0.3 + 1*0.7
        try expectClose(gate.vadSmoothed, 0.7, accuracy: 1e-4)
        _ = gate.update(vad: 0.0) // falling: 0.7*0.92 + 0*0.08
        try expectClose(gate.vadSmoothed, 0.644, accuracy: 1e-4)
    }),
    ("NoiseGate.voiceAboveThresholdPassesAtUnity", {
        var gate = NoiseGate()
        gate.strength = 75 // T = 0.2 + 0.45*0.57 = 0.4565
        let g = gate.update(vad: 1.0) // vadSmoothed = 0.7 > T
        try expectEqual(g, 1.0)
    }),
    ("NoiseGate.silenceDucksAtStrength75", {
        var gate = NoiseGate()
        gate.strength = 75
        // fresh state, vad 0: vadSmoothed stays 0; p=0, c=0.825 → L=0.175
        // gateGain: 1 + 0.08*(0.175-1) = 0.934
        let g = gate.update(vad: 0)
        try expectClose(g, 0.934, accuracy: 1e-4)
    }),
    ("NoiseGate.strength100IsHardGateAndSnapsToZero", {
        var gate = NoiseGate()
        gate.strength = 100 // c = 1.0 → L = 0 below threshold
        for _ in 0..<200 { _ = gate.update(vad: 0) }
        try expectEqual(gate.gateGain, 0.0, "must snap exactly to 0")
    }),
    ("NoiseGate.strength30Boundary", {
        var gate = NoiseGate()
        gate.strength = 30 // T = 0.2, c = 0.51
        // First update: vadSmoothed = 0.7*(0.1/0.7) = 0.1 (< T)
        // L = p(1-c)+(1-c) with p=0.5 → 0.5*0.49+0.49 = 0.735
        // gateGain: 1 + 0.08*(0.735-1) = 0.9788
        let g1 = gate.update(vad: 0.1 / 0.7)
        try expectClose(gate.vadSmoothed, 0.1, accuracy: 1e-4)
        try expectClose(g1, 0.9788, accuracy: 1e-3)
        // Second update at the same VAD: smoothing keeps vadSmoothed = 0.1,
        // gateGain: 0.9788 + 0.08*(0.735-0.9788) = 0.95930
        let g2 = gate.update(vad: gate.vadSmoothed)
        try expectClose(g2, 0.95930, accuracy: 1e-3)
    }),
    ("NoiseGate.gainAttackFasterThanRelease", {
        var gate = NoiseGate()
        gate.strength = 100
        for _ in 0..<200 { _ = gate.update(vad: 0) } // gain → 0
        let g1 = gate.update(vad: 1.0) // L=1, rising: 0 + 0.4*(1-0) = 0.4
        try expectClose(g1, 0.4, accuracy: 1e-4)
    }),
]
