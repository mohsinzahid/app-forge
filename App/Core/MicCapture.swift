import AVFoundation
import CoreAudio

/// Captures the chosen physical mic and delivers 48 kHz mono Float32 blocks.
public final class MicCapture {
    public typealias BufferHandler = (UnsafePointer<Float>, Int) -> Void

    private let engine = AVAudioEngine()
    private var converter: AVAudioConverter?
    private let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                          sampleRate: 48_000, channels: 1,
                                          interleaved: false)!
    private let handler: BufferHandler

    public init(handler: @escaping BufferHandler) {
        self.handler = handler
    }

    public func start(deviceID: AudioObjectID?) throws {
        let input = engine.inputNode
        if let id = deviceID {
            guard let unit = input.audioUnit else { throw HUSHError.noAudioUnit }
            var dev = id
            let err = AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice,
                                           kAudioUnitScope_Global, 0, &dev,
                                           UInt32(MemoryLayout<AudioObjectID>.size))
            guard err == noErr else { throw HUSHError.coreAudio(err) }
        }
        let hwFormat = input.outputFormat(forBus: 0)
        guard hwFormat.sampleRate > 0, hwFormat.channelCount > 0 else { throw HUSHError.noInputDevice }
        converter = AVAudioConverter(from: hwFormat, to: outFormat)
        input.installTap(onBus: 0, bufferSize: 512, format: hwFormat) { [weak self] buffer, _ in
            self?.handle(buffer)
        }
        engine.prepare()
        try engine.start()
    }

    public func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        converter = nil
    }

    private func handle(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }
        let ratio = outFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity) else { return }
        var fed = false
        var convErr: NSError?
        let status = converter.convert(to: out, error: &convErr) { _, outStatus in
            if fed {
                outStatus.pointee = .noDataNow
                return nil
            }
            fed = true
            outStatus.pointee = .haveData
            return buffer
        }
        guard status != .error, convErr == nil,
              out.frameLength > 0, let ch = out.floatChannelData else { return }
        handler(ch[0], Int(out.frameLength))
    }
}
