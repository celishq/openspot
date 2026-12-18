import Foundation

extension Manifest {
    static func text(_ text: String, of remote: RemoteSpot, title: String? = nil) throws -> String {
        var lines = text.components(separatedBy: "\n")
        let quoted = { (value: String) in "\"" + value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
        for (key, value) in [(mainKey, remote.url.absoluteString), ("title", title)] {
            guard let value else { continue }
            let top = lines.firstIndex { $0.trimmingCharacters(in: .whitespaces).hasPrefix("[") } ?? lines.endIndex
            if let index = lines[..<top].firstIndex(where: { $0.replacingOccurrences(of: " ", with: "").hasPrefix(key + "=") }) {
                lines[index] = "\(key) = \(quoted(value))"
            } else {
                lines.insert("\(key) = \(quoted(value))", at: 0)
            }
        }
        var written = lines.joined(separator: "\n")
        let folder = "\(remote.id).\(SpotPackage.fileExtension)"
        if !Manifest(text: written, folder: folder).uses.contains(SpotUse.network.rawValue) {
            written += "\n[\(usesKey)]\n\(SpotUse.network.rawValue) = \"Runs on \(remote.host).\"\n"
        }
        let manifest = Manifest(text: written, folder: folder)
        if let fault = manifest.fault { throw SpotError.failed(1, "The \(fileName) of \(remote.url.absoluteString) cannot load: \(fault)") }
        guard manifest.remoteSpot == remote else { throw SpotError.failed(1, "The \(fileName) of \(remote.url.absoluteString) cannot load.") }
        return written
    }
}
