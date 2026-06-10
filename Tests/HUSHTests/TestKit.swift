import Foundation

// Micro test harness: this machine has Command Line Tools only, so neither
// XCTest nor swift-testing is available. Same test cases, tiny runner.

struct TestFailure: Error, CustomStringConvertible {
    let message: String
    let file: StaticString
    let line: UInt
    var description: String { "\(file):\(line): \(message)" }
}

struct TestSkip: Error {
    let reason: String
}

func expect(_ condition: Bool, _ message: @autoclosure () -> String = "expected true",
            file: StaticString = #filePath, line: UInt = #line) throws {
    if !condition {
        throw TestFailure(message: message(), file: file, line: line)
    }
}

func expectEqual<T: Equatable>(_ a: T, _ b: T, _ message: @autoclosure () -> String = "",
                               file: StaticString = #filePath, line: UInt = #line) throws {
    if a != b {
        throw TestFailure(message: "\(a) != \(b) \(message())", file: file, line: line)
    }
}

func expectClose(_ a: Float, _ b: Float, accuracy: Float,
                 file: StaticString = #filePath, line: UInt = #line) throws {
    if a.isNaN || b.isNaN || abs(a - b) > accuracy {
        throw TestFailure(message: "\(a) is not within \(accuracy) of \(b)", file: file, line: line)
    }
}

func expectThrows(_ message: @autoclosure () -> String = "expected an error",
                  file: StaticString = #filePath, line: UInt = #line,
                  _ body: () throws -> Void) throws {
    do {
        try body()
    } catch {
        return
    }
    throw TestFailure(message: message(), file: file, line: line)
}

typealias TestCase = (name: String, run: () throws -> Void)

func runTests(_ tests: [TestCase]) -> Never {
    let filter = CommandLine.arguments.dropFirst().first
    var passed = 0, failed = 0, skipped = 0
    for test in tests {
        if let f = filter, !test.name.localizedCaseInsensitiveContains(f) { continue }
        do {
            try test.run()
            print("PASS  \(test.name)")
            passed += 1
        } catch let skip as TestSkip {
            print("SKIP  \(test.name) — \(skip.reason)")
            skipped += 1
        } catch {
            print("FAIL  \(test.name)")
            print("      \(error)")
            failed += 1
        }
    }
    print("\n\(passed) passed, \(failed) failed, \(skipped) skipped")
    exit(failed == 0 ? 0 : 1)
}
