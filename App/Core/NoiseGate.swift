/// VAD-driven noise gate — exact port of the HUSH Chrome extension worklet.
/// All constants are part of the product behavior; do not tune them here.
public struct NoiseGate: Sendable {
    public private(set) var vadSmoothed: Float = 0
    public private(set) var gateGain: Float = 1
    /// 0...100, default 75 (matches the extension)
    public var strength: Float = 75

    public init() {}

    /// Feed one frame's VAD probability; returns the smoothed gain to apply.
    public mutating func update(vad: Float) -> Float {
        if vad > vadSmoothed {
            vadSmoothed = vadSmoothed * 0.3 + vad * 0.7
        } else {
            vadSmoothed = vadSmoothed * 0.92 + vad * 0.08
        }

        let n = strength / 100
        let target: Float
        if n < 0.3 {
            target = 1
        } else {
            let threshold: Float = 0.2 + (n - 0.3) * 0.57
            if vadSmoothed > threshold {
                target = 1
            } else {
                let p = vadSmoothed / threshold
                let c: Float = 0.3 + n * 0.7
                target = max(p * (1 - c) + (1 - c), 0)
            }
        }

        if target > gateGain {
            gateGain += 0.4 * (target - gateGain)
        } else {
            gateGain += 0.08 * (target - gateGain)
        }
        if gateGain < 0.002 { gateGain = 0 }
        return gateGain
    }
}
