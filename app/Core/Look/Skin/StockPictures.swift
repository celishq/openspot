import Foundation

public enum StockPictures {
    public static let folder = Bundle.main.url(forResource: "Pictures", withExtension: nil)
    private static let kinds: Set<String> = ["png", "jpg", "jpeg", "heic", "webp"]

    public static func read(in folder: URL? = folder) -> [URL] {
        guard let folder, let names = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return names
            .filter { kinds.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    public static func isStock(_ picture: URL, among stock: [URL]) -> Bool {
        let title = picture.deletingPathExtension().lastPathComponent
        return stock.contains { item in
            let name = item.deletingPathExtension().lastPathComponent
            return title == name || title.hasPrefix("\(name) ")
        }
    }
}
