import Foundation

public struct StorePage: Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let from: String
    public let updated: String?
    public let readme: [String]
    public let shown: [StoreReadmeLine]
    public let trust: [ReviewLine]
    public let uses: [SpotStanding.UseNeeds]
    public let button: StoreButton
    public let hasSample: Bool
    public let runsSample: Bool
    public let preview: StorePreview
    public let files: [StoreFile]
    public let authors: [Author]
    public let runs: [SignedRun]
    public let releases: [SignedRelease]
    public let isFile: Bool
}
