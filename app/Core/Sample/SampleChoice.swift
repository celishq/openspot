public struct SampleChoice: Equatable, Sendable {
    public let sample: Int
    public let form: SampleForm

    public init(sample: Int, form: SampleForm) {
        self.sample = sample
        self.form = form
    }
}
