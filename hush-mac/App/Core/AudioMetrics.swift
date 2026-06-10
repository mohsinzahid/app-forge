public struct AudioMetrics: Sendable {
    public let inputDB: Float
    public let outputDB: Float
    public let reductionDB: Float
    public let vad: Float

    public init(inputDB: Float, outputDB: Float, reductionDB: Float, vad: Float) {
        self.inputDB = inputDB
        self.outputDB = outputDB
        self.reductionDB = reductionDB
        self.vad = vad
    }
}
