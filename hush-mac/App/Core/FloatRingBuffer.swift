import os

/// Single-producer/single-consumer float ring. Index updates are guarded by an
/// unfair lock; critical sections are tiny (one block copy), acceptable for
/// 10 ms audio blocks in v1.
public final class FloatRingBuffer: @unchecked Sendable {
    private var buf: [Float]
    private let mask: Int
    private var head = 0 // monotonically increasing write position
    private var tail = 0 // monotonically increasing read position
    private let lock = OSAllocatedUnfairLock()

    public init(capacityPowerOfTwo capacity: Int) {
        precondition(capacity > 0 && (capacity & (capacity - 1)) == 0,
                     "capacity must be a power of two")
        buf = [Float](repeating: 0, count: capacity)
        mask = capacity - 1
    }

    public var availableToRead: Int {
        lock.withLock { head - tail }
    }

    public func write(_ samples: UnsafePointer<Float>, count: Int) {
        lock.withLock {
            for i in 0..<count {
                buf[(head + i) & mask] = samples[i]
            }
            head += count
            if head - tail > buf.count {
                tail = head - buf.count // overwrite: drop oldest
            }
        }
    }

    public func write(_ samples: [Float], count: Int) {
        samples.withUnsafeBufferPointer { write($0.baseAddress!, count: count) }
    }

    @discardableResult
    public func read(into out: UnsafeMutablePointer<Float>, count: Int) -> Bool {
        lock.withLock {
            guard head - tail >= count else { return false }
            for i in 0..<count {
                out[i] = buf[(tail + i) & mask]
            }
            tail += count
            return true
        }
    }

    @discardableResult
    public func read(into out: inout [Float], count: Int) -> Bool {
        out.withUnsafeMutableBufferPointer { read(into: $0.baseAddress!, count: count) }
    }
}
