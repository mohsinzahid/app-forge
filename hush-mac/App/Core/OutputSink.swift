import AVFoundation
import CoreAudio

/// Plays a mono 48 kHz ring buffer to a specific output device
/// (the HUSH virtual device, or the default output for monitor mode).
/// Mono is upmixed to the device's channels by the engine's mixer.
public final class OutputSink {
    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private let ring: FloatRingBuffer
    private let format = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                       sampleRate: 48_000, channels: 1,
                                       interleaved: false)!

    public init(ring: FloatRingBuffer) {
        self.ring = ring
    }

    public func start(deviceID: AudioObjectID?) throws {
        if let id = deviceID {
            guard let unit = engine.outputNode.audioUnit else { throw HUSHError.noAudioUnit }
            var dev = id
            let err = AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice,
                                           kAudioUnitScope_Global, 0, &dev,
                                           UInt32(MemoryLayout<AudioObjectID>.size))
            guard err == noErr else { throw HUSHError.coreAudio(err) }
        }
        let ring = self.ring
        let src = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let mData = buffers[0].mData else { return noErr }
            let ptr = mData.assumingMemoryBound(to: Float.self)
            if !ring.read(into: ptr, count: Int(frameCount)) {
                memset(mData, 0, Int(frameCount) * MemoryLayout<Float>.size)
            }
            return noErr
        }
        source = src
        engine.attach(src)
        engine.connect(src, to: engine.mainMixerNode, format: format)
        engine.prepare()
        try engine.start()
    }

    public func stop() {
        engine.stop()
        if let s = source { engine.detach(s) }
        source = nil
    }
}
