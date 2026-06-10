import Foundation

public enum HUSHError: Error, CustomStringConvertible {
    case coreAudio(OSStatus)
    case noInputDevice
    case noAudioUnit
    case driverMissing
    case rnnoiseInitFailed

    public var description: String {
        switch self {
        case .coreAudio(let s): return "CoreAudio error \(s)"
        case .noInputDevice: return "no usable input device"
        case .noAudioUnit: return "audio unit unavailable"
        case .driverMissing: return "HUSH driver not installed"
        case .rnnoiseInitFailed: return "RNNoise failed to initialize"
        }
    }
}
