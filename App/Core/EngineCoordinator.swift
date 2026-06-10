import Foundation
import CoreAudio
import Combine

/// Owns the whole pipeline. Main-actor observable for SwiftUI.
/// The capture callback (`pump`) runs on the audio tap thread and touches only
/// the `nonisolated` rings and the `nonisolated(unsafe)` processor/flags,
/// which are (re)assigned only while engines are stopped.
@MainActor
public final class EngineCoordinator: ObservableObject {
    public enum State: Equatable {
        case stopped
        case running
        case driverMissing
        case failed(String)
    }

    @Published public private(set) var state: State = .stopped
    @Published public private(set) var metrics: AudioMetrics?
    @Published public private(set) var inputDevices: [AudioDeviceInfo] = []
    @Published public var enabled: Bool {
        didSet {
            unsafeProcessor?.enabled = enabled
            UserDefaults.standard.set(enabled, forKey: "enabled")
        }
    }
    @Published public var strength: Double {
        didSet {
            unsafeProcessor?.strength = Float(strength)
            UserDefaults.standard.set(strength, forKey: "strength")
        }
    }
    @Published public var monitor: Bool {
        didSet {
            UserDefaults.standard.set(monitor, forKey: "monitor")
            applyMonitor()
        }
    }
    /// nil = follow system default input
    @Published public var selectedMicUID: String? {
        didSet {
            UserDefaults.standard.set(selectedMicUID, forKey: "micUID")
            restart()
        }
    }

    private var capture: MicCapture?
    private var virtualSink: OutputSink?
    private var monitorSink: OutputSink?
    private nonisolated let sinkRing = FloatRingBuffer(capacityPowerOfTwo: 16384)
    private nonisolated let monitorRing = FloatRingBuffer(capacityPowerOfTwo: 16384)
    private nonisolated(unsafe) var unsafeProcessor: NoiseProcessor?
    private nonisolated(unsafe) var unsafeMonitorOn = false
    private nonisolated(unsafe) var unsafeVirtualOn = false
    private var restartWorkItem: DispatchWorkItem?

    public init() {
        let d = UserDefaults.standard
        enabled = d.object(forKey: "enabled") as? Bool ?? true
        strength = d.object(forKey: "strength") as? Double ?? 75
        monitor = d.object(forKey: "monitor") as? Bool ?? false
        selectedMicUID = d.string(forKey: "micUID")
        refreshDevices()
        installHardwareListener()
    }

    public var driverInstalled: Bool { DeviceManager.hushDevice() != nil }

    public func refreshDevices() {
        inputDevices = DeviceManager.inputDevices()
    }

    public func start() {
        stop()
        refreshDevices()
        let hush = DeviceManager.hushDevice()

        // Spec: RNNoise init failure must not kill audio — run raw passthrough.
        let proc = NoiseProcessor()
        if let proc {
            proc.enabled = enabled
            proc.strength = Float(strength)
            proc.onMetrics = { [weak self] m in
                DispatchQueue.main.async { self?.metrics = m }
            }
        }
        unsafeProcessor = proc
        unsafeMonitorOn = monitor
        unsafeVirtualOn = (hush != nil)

        let cap = MicCapture { [weak self] samples, count in
            self?.pump(samples, count)
        }
        let vSink = OutputSink(ring: sinkRing)
        let mSink = OutputSink(ring: monitorRing)
        do {
            try cap.start(deviceID: resolvedMicID())
            if let hush { try vSink.start(deviceID: hush.id) }
            if monitor { try mSink.start(deviceID: nil) }
        } catch {
            cap.stop(); vSink.stop(); mSink.stop()
            unsafeProcessor = nil
            state = .failed(String(describing: error))
            return
        }
        capture = cap
        virtualSink = hush != nil ? vSink : nil
        monitorSink = monitor ? mSink : nil

        if hush == nil {
            state = .driverMissing // monitor-only mode keeps working
        } else if proc == nil {
            state = .failed(HUSHError.rnnoiseInitFailed.description + " — passing raw audio")
        } else {
            state = .running
        }
    }

    public func stop() {
        capture?.stop(); capture = nil
        virtualSink?.stop(); virtualSink = nil
        monitorSink?.stop(); monitorSink = nil
        unsafeProcessor = nil
        unsafeVirtualOn = false
        if state == .running { state = .stopped }
    }

    public func restart() {
        if state != .stopped { start() }
    }

    // MARK: - private

    private func resolvedMicID() -> AudioObjectID? {
        if let uid = selectedMicUID,
           let dev = inputDevices.first(where: { $0.uid == uid }) {
            return dev.id
        }
        return DeviceManager.defaultInputID()
    }

    /// Audio tap thread hot path: capture block → processor → rings.
    private nonisolated func pump(_ samples: UnsafePointer<Float>, _ count: Int) {
        guard count > 0 else { return }
        var out = [Float](repeating: 0, count: count)
        out.withUnsafeMutableBufferPointer { outPtr in
            if let proc = unsafeProcessor {
                proc.process(samples, outPtr.baseAddress!, frames: count)
            } else {
                outPtr.baseAddress!.update(from: samples, count: count) // raw passthrough
            }
            if unsafeVirtualOn { sinkRing.write(outPtr.baseAddress!, count: count) }
            if unsafeMonitorOn { monitorRing.write(outPtr.baseAddress!, count: count) }
        }
    }

    private func applyMonitor() {
        unsafeMonitorOn = monitor
        guard state != .stopped else { return }
        if monitor, monitorSink == nil {
            let m = OutputSink(ring: monitorRing)
            try? m.start(deviceID: nil)
            monitorSink = m
        } else if !monitor {
            monitorSink?.stop()
            monitorSink = nil
        }
    }

    private func installHardwareListener() {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject), &addr, DispatchQueue.main
        ) { [weak self] _, _ in
            self?.deviceTopologyChanged()
        }
    }

    private func deviceTopologyChanged() {
        refreshDevices()
        // Debounce: device lists flap during coreaudiod restarts.
        restartWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.state != .stopped { self.start() }
        }
        restartWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }
}
