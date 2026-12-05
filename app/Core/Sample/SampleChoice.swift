public struct SampleChoice: Equatable, Sendable {
    public let sample: Int
    public let size: SampleSize

    public init(sample: Int, size: SampleSize) {
        self.sample = sample
        self.size = size
    }
}
