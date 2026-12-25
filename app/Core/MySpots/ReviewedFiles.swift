import Foundation

struct ReviewedFiles: Equatable, Sendable {
    private let files: SpotDigest
    private let proof: SpotProof?

    init(_ package: SpotPackage) {
        files = SpotDigest(package.files)
        proof = package.proof
    }

    func areSame(as paths: [String], in folder: URL) throws -> Bool {
        try ReviewedFiles(SpotPackage(paths: paths, in: folder)) == self
    }
}
