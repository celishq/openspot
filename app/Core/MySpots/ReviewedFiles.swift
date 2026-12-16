import Foundation

enum ReviewedFiles: Equatable, Sendable {
    case package(SpotPackage)
    case hash(String)

    func areSame(as paths: [String], in folder: URL) throws -> Bool {
        switch self {
        case .package(let package): try SpotPackage(paths: paths, in: folder) == package
        case .hash(let hash): try paths.first.map { try SpotRevision.hash(of: folder.appendingPathComponent($0)) } == hash
        }
    }
}
