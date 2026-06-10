import Foundation

public enum WAVError: Error, CustomStringConvertible {
    case notRIFF, missingChunk(String), unsupportedFormat(String), wrongSampleRate(Double)
    public var description: String {
        switch self {
        case .notRIFF: return "not a RIFF/WAVE file"
        case .missingChunk(let c): return "missing chunk: \(c)"
        case .unsupportedFormat(let f): return "unsupported format: \(f)"
        case .wrongSampleRate(let r): return "sample rate is \(r), need 48000 (convert: afconvert -f WAVE -d LEI16@48000 in.wav out.wav)"
        }
    }
}

/// Minimal RIFF reader/writer: reads PCM16/Float32 at 48 kHz (any channel
/// count, mixed down to mono); writes PCM16 mono 48 kHz.
public enum WAV {
    public static func readMono48k(url: URL) throws -> [Float] {
        let data = try Data(contentsOf: url)
        guard data.count > 44,
              String(data: data[0..<4], encoding: .ascii) == "RIFF",
              String(data: data[8..<12], encoding: .ascii) == "WAVE" else { throw WAVError.notRIFF }

        func u16(_ o: Int) -> UInt16 { UInt16(data[o]) | UInt16(data[o+1]) << 8 }
        func u32(_ o: Int) -> UInt32 {
            UInt32(data[o]) | UInt32(data[o+1]) << 8 | UInt32(data[o+2]) << 16 | UInt32(data[o+3]) << 24
        }

        var offset = 12
        var fmt: (format: UInt16, channels: Int, rate: Double, bits: Int)? = nil
        var pcm: Data? = nil
        while offset + 8 <= data.count {
            let id = String(data: data[offset..<offset+4], encoding: .ascii) ?? ""
            let size = Int(u32(offset + 4))
            let body = offset + 8
            if id == "fmt ", body + 16 <= data.count {
                fmt = (u16(body), Int(u16(body + 2)), Double(u32(body + 4)), Int(u16(body + 14)))
            } else if id == "data", body + size <= data.count {
                pcm = data.subdata(in: body..<body + size)
            }
            offset = body + size + (size & 1)
        }
        guard let f = fmt else { throw WAVError.missingChunk("fmt ") }
        guard let payload = pcm else { throw WAVError.missingChunk("data") }
        guard f.rate == 48000 else { throw WAVError.wrongSampleRate(f.rate) }

        let ch = max(1, f.channels)
        var mono: [Float]
        switch (f.format, f.bits) {
        case (1, 16): // PCM16
            let frames = payload.count / (2 * ch)
            mono = [Float](repeating: 0, count: frames)
            payload.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                let p = raw.bindMemory(to: Int16.self)
                for i in 0..<frames {
                    var acc: Float = 0
                    for c in 0..<ch { acc += Float(Int16(littleEndian: p[i * ch + c])) }
                    mono[i] = acc / Float(ch) / 32768
                }
            }
        case (3, 32): // IEEE Float32
            let frames = payload.count / (4 * ch)
            mono = [Float](repeating: 0, count: frames)
            payload.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                let p = raw.bindMemory(to: Float.self)
                for i in 0..<frames {
                    var acc: Float = 0
                    for c in 0..<ch { acc += p[i * ch + c] }
                    mono[i] = acc / Float(ch)
                }
            }
        default:
            throw WAVError.unsupportedFormat("format=\(f.format) bits=\(f.bits)")
        }
        return mono
    }

    public static func write(url: URL, samples: [Float]) throws {
        var data = Data()
        func append(_ s: String) { data.append(s.data(using: .ascii)!) }
        func appendLE<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        let byteCount = samples.count * 2
        append("RIFF"); appendLE(UInt32(36 + byteCount)); append("WAVE")
        append("fmt "); appendLE(UInt32(16)); appendLE(UInt16(1)); appendLE(UInt16(1))
        appendLE(UInt32(48000)); appendLE(UInt32(48000 * 2)); appendLE(UInt16(2)); appendLE(UInt16(16))
        append("data"); appendLE(UInt32(byteCount))
        for s in samples {
            // Round (not truncate) at the same 32768 scale the reader uses.
            let scaled = (max(-1, min(1, s)) * 32768).rounded()
            appendLE(Int16(max(-32768, min(32767, scaled))))
        }
        try data.write(to: url)
    }
}
