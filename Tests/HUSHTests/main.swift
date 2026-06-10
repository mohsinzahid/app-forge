import HUSHCore

let placeholderTests: [TestCase] = [
    ("Placeholder.version", {
        try expectEqual(HUSHCoreInfo.version, "0.1.0")
    }),
]

runTests(placeholderTests + rnnoiseSmokeTests)
