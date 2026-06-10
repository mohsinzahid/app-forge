import HUSHCore

let deviceManagerTests: [TestCase] = [
    ("DeviceManager.listsDevices", {
        let devices = DeviceManager.allDevices()
        try expect(!devices.isEmpty, "a Mac always has at least one audio device")
        for d in devices {
            try expect(!d.uid.isEmpty, "uid empty for device id \(d.id)")
            try expect(!d.name.isEmpty, "name empty for device id \(d.id)")
        }
    }),
    ("DeviceManager.inputDevicesExcludeHUSH", {
        for d in DeviceManager.inputDevices() {
            try expect(!d.name.hasPrefix("HUSH"), "\(d.name) should be excluded from mic picker")
        }
    }),
    ("DeviceManager.findsHUSHDeviceIfDriverInstalled", {
        guard let hush = DeviceManager.hushDevice() else {
            throw TestSkip(reason: "HUSH driver not installed on this machine yet")
        }
        try expect(hush.hasOutput, "we must be able to play into the HUSH device")
        try expect(hush.hasInput, "apps must be able to record from it")
    }),
]
