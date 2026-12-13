import Foundation

enum BuiltClient {
    static let url = Bundle(for: FakeHost.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot")

    static func copy(to place: URL) throws {
        try FileManager.default.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: url, to: place)
    }
}
