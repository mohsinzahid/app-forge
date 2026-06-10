import RNNoiseC

let rnnoiseSmokeTests: [TestCase] = [
    ("RNNoise.frameSizeIs480", {
        try expectEqual(rnnoise_get_frame_size(), 480)
    }),
    ("RNNoise.createProcessDestroy", {
        guard let st = rnnoise_create(nil) else {
            throw TestFailure(message: "rnnoise_create returned nil", file: #filePath, line: #line)
        }
        defer { rnnoise_destroy(st) }
        var inBuf = [Float](repeating: 0, count: 480)
        var outBuf = [Float](repeating: 0, count: 480)
        let vad = rnnoise_process_frame(st, &outBuf, &inBuf)
        try expect(vad >= 0 && vad <= 1, "VAD out of range: \(vad)")
    }),
]
