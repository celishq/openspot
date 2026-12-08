import Foundation

public struct StorePage: Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let from: String
    public let updated: String?
    public let readme: Readme
    public let shown: [ReadmeBlock]
    public let trust: [ReviewLine]
    public let sentences: [ReviewSentence]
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

    public var warning: Remark? {
        guard button == .install, spot.uses.contains(.fullAccess) else { return nil }
        let trust = signer.map { "Install it only if you trust \($0)." } ?? "No one signed it, so install it only if you trust where it came from."
        return Remark(
            "\(spot.name) runs outside the sandbox. It can read and change your files, reach the network and control your other apps, with each permission you gave Openspot. \(trust)",
            symbol: "exclamationmark.shield.fill", tone: .warn
        )
    }
}
