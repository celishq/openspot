import Foundation

extension URL {
    init(typed path: String, in folder: URL) {
        let expanded = (path as NSString).expandingTildeInPath
        self = (expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded) : folder.appendingPathComponent(expanded)).standardizedFileURL
    }
}
