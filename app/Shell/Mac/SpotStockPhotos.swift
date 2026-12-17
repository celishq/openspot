import Foundation

enum SpotStockPhotos {
    private static let root = URL(fileURLWithPath: "/System/Library/Desktop Pictures", isDirectory: true)
    private static let pictures = (root.appendingPathComponent(".thumbnails", isDirectory: true), "heic", ["hello Grey Light", "hello Blue Light", "hello Purple Light", "hello Green Light", "hello Orange Light", "iMac Silver", "Solar Gradients", "Motion Blue Light", "Radial Sky Blue"])
    private static let colours = (root.appendingPathComponent("Solid Colors", isDirectory: true), "png", ["Silver", "Soft Pink", "Blue Violet", "Teal", "Space Gray", "Stone"])
    private static let names = pictures.2 + colours.2

    static func read() async -> [URL] {
        await Task.detached(priority: .utility) {
            [pictures, colours].flatMap { folder, kind, names in names.map { folder.appendingPathComponent("\($0).\(kind)") } }
                .filter { FileManager.default.fileExists(atPath: $0.path) }
        }.value
    }

    static func isStock(_ picture: URL) -> Bool {
        let title = picture.deletingPathExtension().lastPathComponent
        return names.contains { title == $0 || title.hasPrefix("\($0) ") }
    }
}
