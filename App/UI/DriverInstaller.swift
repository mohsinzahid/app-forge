import Foundation
import AppKit

enum DriverInstaller {
    /// Runs install-driver.sh with admin privileges via AppleScript.
    /// Prefers the copy bundled in the app's Resources (next to HUSH.driver),
    /// falling back to the repo checkout for development runs.
    static func install(completion: @escaping (String) -> Void) {
        let candidates = [
            Bundle.main.path(forResource: "install-driver", ofType: "sh"),
            repoScriptPath(),
        ].compactMap { $0 }
        guard let script = candidates.first(where: { FileManager.default.fileExists(atPath: $0) }) else {
            completion("install-driver.sh not found — run Scripts/install-driver.sh manually")
            return
        }
        DispatchQueue.global().async {
            let quoted = script.replacingOccurrences(of: "\"", with: "\\\"")
            let osa = "do shell script \"/bin/bash \\\"\(quoted)\\\"\" with administrator privileges"
            var error: NSDictionary?
            let result = NSAppleScript(source: osa)?.executeAndReturnError(&error)
            DispatchQueue.main.async {
                if let error {
                    completion("Install failed: \(error[NSAppleScript.errorMessage] ?? "unknown")")
                } else {
                    completion(result?.stringValue ?? "Installed — give it ~5 seconds")
                }
            }
        }
    }

    private static func repoScriptPath() -> String? {
        let cwd = FileManager.default.currentDirectoryPath
        let p = cwd + "/Scripts/install-driver.sh"
        return FileManager.default.fileExists(atPath: p) ? p : nil
    }
}
