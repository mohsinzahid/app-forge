import Foundation
import HUSHCore

func usage() -> Never {
    print("""
    usage: hush-process <in.wav> <out.wav> [--strength N]
      in.wav must be 48 kHz (PCM16 or Float32). Output is 48 kHz mono PCM16.
      Convert first if needed: afconvert -f WAVE -d LEI16@48000 in.wav in48.wav
    """)
    exit(2)
}

var args = Array(CommandLine.arguments.dropFirst())
var strength: Float = 75
if let i = args.firstIndex(of: "--strength"), i + 1 < args.count, let v = Float(args[i + 1]) {
    strength = v
    args.removeSubrange(i...(i + 1))
}
guard args.count == 2 else { usage() }

do {
    let input = try WAV.readMono48k(url: URL(fileURLWithPath: args[0]))
    guard let processor = NoiseProcessor() else {
        fputs("error: RNNoise init failed\n", stderr)
        exit(1)
    }
    processor.strength = strength
    var totalReduction: Float = 0
    var metricCount = 0
    processor.onMetrics = { m in
        totalReduction += m.reductionDB
        metricCount += 1
    }
    var output = [Float](repeating: 0, count: input.count)
    let block = NoiseProcessor.frameSize
    var pos = 0
    input.withUnsafeBufferPointer { inPtr in
        output.withUnsafeMutableBufferPointer { outPtr in
            while pos + block <= input.count {
                processor.process(inPtr.baseAddress! + pos, outPtr.baseAddress! + pos, frames: block)
                pos += block
            }
        }
    }
    try WAV.write(url: URL(fileURLWithPath: args[1]), samples: Array(output[0..<pos]))
    let avg = metricCount > 0 ? totalReduction / Float(metricCount) : 0
    print(String(format: "done: %d samples, strength %.0f, avg reduction %.1f dB", pos, strength, avg))
} catch {
    fputs("error: \(error)\n", stderr)
    exit(1)
}
