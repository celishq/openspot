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
}
