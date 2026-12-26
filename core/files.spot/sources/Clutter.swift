import Foundation

/// The folders that tools make and a person seldom looks in, such as build output, dependencies and caches. It knows
/// them by the marks they leave on disk: a `.gitignore` that lists the folder, a cache mark, or the name `node_modules`.
///
/// It looks only below the person's folders, so a folder that the person listed is never clutter itself.
final class Clutter {
    private let disk: Disk
    private let roots: Set<String>
    private var folders: [String: Bool] = [:]
    private var ignores: [String: Ignore] = [:]

    init(disk: Disk, roots: [String]) {
        self.disk = disk
        self.roots = Set(roots)
    }

    /// Whether a file lies in such a folder, or is one.
    func holds(_ path: String) -> Bool {
        holds(folder: (path as NSString).deletingLastPathComponent) || disk.isFolder(path) && holds(folder: path)
    }

    private func holds(folder: String) -> Bool {
        if let known = folders[folder] { return known }
        guard !roots.contains(folder), folder.count > 1 else { return false }
        let holds = holds(folder: (folder as NSString).deletingLastPathComponent) || isMade(folder)
        folders[folder] = holds
        return holds
    }

    private func isMade(_ folder: String) -> Bool {
        guard isBelowARoot(folder) else { return false }
        if (folder as NSString).lastPathComponent == "node_modules" || disk.isCache(folder) { return true }
        if disk.isRepo(folder) { return false }
        return ignore(of: folder).coversItsFolder || isIgnored(folder)
    }

    private func isBelowARoot(_ folder: String) -> Bool {
        roots.contains { folder.hasPrefix($0 + "/") }
    }

    /// Asks the nearest `.gitignore` first, up to the top of the repo or the person's folder, as git does.
    private func isIgnored(_ folder: String) -> Bool {
        var names = [(folder as NSString).lastPathComponent]
        var place = (folder as NSString).deletingLastPathComponent
        while place.count > 1 {
            if let answer = ignore(of: place).answer(for: names) { return answer }
            if roots.contains(place) || disk.isRepo(place) { return false }
            names.insert((place as NSString).lastPathComponent, at: 0)
            place = (place as NSString).deletingLastPathComponent
        }
        return false
    }

    private func ignore(of folder: String) -> Ignore {
        if let known = ignores[folder] { return known }
        let ignore = Ignore(disk.text(of: folder + "/.gitignore") ?? "")
        ignores[folder] = ignore
        return ignore
    }
}
