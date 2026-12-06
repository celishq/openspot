import Foundation

public struct StorePage: Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let from: String
    public let updated: String?
    public let readme: Readme
    public let shown: [ReadmeBlock]
    public let trust: [ReviewLine]
    public let uses: [SpotStanding.UseNeeds]
    public let button: StoreButton
    public let samples: SpotSamples
    public let files: [StoreFile]
    public let authors: [Author]
    public let runs: [SignedRun]
    public let releases: [SignedRelease]
    public let signer: String?
    public let isFile: Bool
    public let link: URL?
}
