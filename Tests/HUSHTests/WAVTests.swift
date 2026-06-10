import Foundation
import HUSHCore

let wavTests: [TestCase] = [
    ("WAV.writeReadRoundtrip", {
        let samples: [Float] = (0..<4800).map { sin(Float($0) * 0.05) * 0.5 }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("hush-wav-test-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        try WAV.write(url: url, samples: samples)
        let back = try WAV.readMono48k(url: url)
        try expectEqual(back.count, samples.count)
        for i in stride(from: 0, to: samples.count, by: 97) {
            try expectClose(back[i], samples[i], accuracy: 1.0 / 32000)
        }
    }),
    ("WAV.rejectsWrongSampleRate", {
        // Hand-build a tiny 44.1 kHz header
        var data = Data()
        func append(_ s: String) { data.append(s.data(using: .ascii)!) }
        func appendLE<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        append("RIFF"); appendLE(UInt32(36)); append("WAVE")
        append("fmt "); appendLE(UInt32(16)); appendLE(UInt16(1)); appendLE(UInt16(1))
        appendLE(UInt32(44100)); appendLE(UInt32(44100 * 2)); appendLE(UInt16(2)); appendLE(UInt16(16))
        append("data"); appendLE(UInt32(0))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("hush-wav-bad-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        try data.write(to: url)
        try expectThrows {
            _ = try WAV.readMono48k(url: url)
        }
    }),
]
