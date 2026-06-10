import HUSHCore

let floatRingBufferTests: [TestCase] = [
    ("RingBuffer.writeThenReadReturnsSameSamples", {
        let ring = FloatRingBuffer(capacityPowerOfTwo: 8)
        let input: [Float] = [1, 2, 3, 4]
        ring.write(input, count: 4)
        var out = [Float](repeating: 0, count: 4)
        try expect(ring.read(into: &out, count: 4))
        try expectEqual(out, input)
    }),
    ("RingBuffer.readFailsWhenNotEnoughData", {
        let ring = FloatRingBuffer(capacityPowerOfTwo: 8)
        ring.write([1, 2], count: 2)
        var out = [Float](repeating: 0, count: 4)
        try expect(!ring.read(into: &out, count: 4))
        try expectEqual(ring.availableToRead, 2, "failed read must consume nothing")
    }),
    ("RingBuffer.wrapAround", {
        let ring = FloatRingBuffer(capacityPowerOfTwo: 4)
        var out = [Float](repeating: 0, count: 3)
        ring.write([1, 2, 3], count: 3)
        try expect(ring.read(into: &out, count: 3))
        ring.write([4, 5, 6], count: 3) // crosses the wrap point
        try expect(ring.read(into: &out, count: 3))
        try expectEqual(out, [4, 5, 6])
    }),
    ("RingBuffer.overwriteDropsOldest", {
        let ring = FloatRingBuffer(capacityPowerOfTwo: 4)
        ring.write([1, 2, 3, 4, 5, 6], count: 6) // capacity 4 → keeps 3,4,5,6
        try expectEqual(ring.availableToRead, 4)
        var out = [Float](repeating: 0, count: 4)
        try expect(ring.read(into: &out, count: 4))
        try expectEqual(out, [3, 4, 5, 6])
    }),
]
