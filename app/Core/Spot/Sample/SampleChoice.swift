public struct SampleChoice: Equatable, Sendable {
    public let sample: String
    public let size: SampleSize

    public init(sample: String, size: SampleSize) {
        self.sample = sample
        self.size = size
    }
}
