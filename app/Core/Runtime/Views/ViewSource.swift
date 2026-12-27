import CryptoKit
import Foundation

struct ViewSource: Equatable, Sendable {
    let path: String
    let text: Data
    let macOS: MacVersion

    init(path: String, text: Data, macOS: MacVersion) {
        self.path = path
        self.text = text
        self.macOS = macOS
    }

    init(contentsOf url: URL) throws {
        guard let text = try? Data(contentsOf: url) else {
            throw SpotError.fault("Openspot cannot find the view \(url.lastPathComponent).")
        }
        self.init(path: url.path, text: text, macOS: Self.readNeededMacOS(of: url))
    }

    var name: String {
        (path as NSString).lastPathComponent
    }

    var hash: String {
        let version = macOS == Manifest.macOSOfUndeclaredCode ? "" : "\(Manifest.macOSKey) \(macOS)\n"
        return SHA256.hash(data: Data((ViewLibrary.prelude + version).utf8) + text).map { String(format: "%02x", $0) }.joined()
    }

    var libraryPath: String {
        "\((path as NSString).deletingPathExtension).\(hash).\(ViewLibrary.libraryExtension)"
    }

    private static func readNeededMacOS(of url: URL) -> MacVersion {
        let parts = url.standardizedFileURL.pathComponents
        guard let root = parts.lastIndex(where: { ($0 as NSString).pathExtension == SpotPackage.fileExtension }), root < parts.count - 1 else { return Manifest.macOSOfUndeclaredCode }
        let folder = URL(fileURLWithPath: NSString.path(withComponents: Array(parts[...root])), isDirectory: true)
        return Manifest(folder: folder).neededMacOS(ofView: parts[(root + 1)...].joined(separator: "/"))
    }
}
