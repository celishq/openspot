import Foundation

/// The boards in a folder and in the folders inside it, as the Draw spot and the board window list them: as a tree of
/// folders and boards, or as every board, newest first, each with its title and its picture.
struct Shelf {
    struct Entry: Identifiable, Equatable {
        let file: URL
        let title: String
        let edited: Date

        var id: URL { file }

        /// The picture that the board saves beside itself.
        var picture: URL { file.deletingPathExtension().appendingPathExtension("png") }
    }

    /// One place in the tree: a folder with what it holds, or a board.
    struct Node: Identifiable, Equatable {
        let url: URL
        let title: String
        let edited: Date
        let isFolder: Bool
        var children: [Node] = []

        var id: URL { url }

        /// The picture of a board.
        var picture: URL { url.deletingPathExtension().appendingPathExtension("png") }
    }

    let folder: URL
    /// The paths of the boards and folders on their way to the Trash, which no list shows.
    var leaving: Set<String> = []

    /// The folders and boards at the top, folders first by name, then boards newest first.
    var tree: [Node] {
        nodes(in: folder)
    }

    /// Every board in every folder, newest first.
    var entries: [Entry] {
        boards(in: folder).sorted { $0.edited > $1.edited }
    }

    /// The boards whose title holds the words, ignoring case and accents, also when the words were typed with the other
    /// keyboard layout, such as еуіе for test. Empty words match each board.
    func entries(matching words: String) -> [Entry] {
        let words = words.trimmingCharacters(in: .whitespaces)
        guard !words.isEmpty else { return entries }
        let forms = [words, Self.retyped(words, from: Self.cyrillic, to: Self.latin), Self.retyped(words, from: Self.latin, to: Self.cyrillic)]
        return entries.filter { entry in
            forms.contains { entry.title.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    /// The keys of a Mac keyboard in the Ukrainian and Russian layouts, and the same keys in the English one.
    private static let cyrillic = Array("йцукенгшщзхїфівапролджєячсмитьбюыэъё")
    private static let latin = Array("qwertyuiop[]asdfghjkl;'zxcvbnm,.s']`")

    /// The words as the same keys give them in the other layout.
    private static func retyped(_ words: String, from: [Character], to: [Character]) -> String {
        String(words.lowercased().map { key in from.firstIndex(of: key).map { to[$0] } ?? key })
    }

    /// The folder where a new board or folder goes: the picked folder, the folder of the picked board, or the top.
    func place(for pick: URL?) -> URL {
        guard let pick else { return folder }
        return Self.isFolder(pick) ? pick : pick.deletingLastPathComponent()
    }

    /// Gives a board a new title, or a folder a new name, and returns where it now is. A name of only spaces changes
    /// nothing, and a slash or a colon in a folder's name becomes a dash.
    @discardableResult
    func rename(_ url: URL, to title: String) throws -> URL {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return url }
        if Self.isFolder(url) {
            let name = title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            let moved = url.deletingLastPathComponent().appendingPathComponent(name, isDirectory: true)
            guard moved.standardizedFileURL != url.standardizedFileURL else { return url }
            try FileManager.default.moveItem(at: url, to: moved)
            return moved
        }
        var board = try Board.load(from: url)
        board.title = title
        try board.save(to: url)
        return url
    }

    /// Hands each file of a board, or of every board in a folder, to `trash`, and removes the folders that this empties,
    /// since `openspot file remove` takes only files. A board goes before its picture and its images, so a board that
    /// `trash` refuses stays whole, and what follows it in the folder stays too.
    func discard(_ url: URL, trash: (URL) throws -> Void) throws {
        if Self.isFolder(url) {
            for inner in contents(of: url) { try discard(inner, trash: trash) }
            try empty(url, trash: trash)
            return
        }
        try trash(url)
        let base = url.deletingPathExtension()
        for part in [base.appendingPathExtension("png"), base.appendingPathExtension("assets")] where FileManager.default.fileExists(atPath: part.path) {
            try? empty(part, trash: trash)
        }
    }

    /// Hands a file, or each file under a folder, to `trash`, and removes the folder when nothing is left in it.
    private func empty(_ url: URL, trash: (URL) throws -> Void) throws {
        guard (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { return try trash(url) }
        for inner in try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) { try empty(inner, trash: trash) }
        guard rmdir(url.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }

    /// Writes a new empty board in a folder, or at the top, and returns its file.
    @discardableResult
    func make(in place: URL?) throws -> URL {
        let file = (place ?? folder).appendingPathComponent(UUID().uuidString.lowercased()).appendingPathExtension("json")
        try Board().save(to: file)
        return file
    }

    /// Makes a new folder with a free name, such as New Folder 2, in a folder or at the top.
    func makeFolder(in place: URL?) throws -> URL {
        let parent = place ?? folder
        let made = parent.appendingPathComponent(free("New Folder", in: parent), isDirectory: true)
        try FileManager.default.createDirectory(at: made, withIntermediateDirectories: false)
        return made
    }

    /// Moves a board with its picture and its images, or a folder, into a folder, and returns where it now is. A folder
    /// never moves into itself, and a folder whose name is taken there takes a free one.
    @discardableResult
    func move(_ url: URL, into target: URL) throws -> URL {
        let target = URL(fileURLWithPath: target.standardizedFileURL.path, isDirectory: true)
        if url.deletingLastPathComponent().standardizedFileURL.path == target.path { return url }
        if Self.isFolder(url) {
            guard !(target.path + "/").hasPrefix(url.standardizedFileURL.path + "/") else {
                throw CocoaError(.fileWriteInvalidFileName)
            }
            let name = free(url.lastPathComponent, in: target)
            let moved = target.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.moveItem(at: url, to: moved)
            return moved
        }
        let base = url.deletingPathExtension()
        let moved = target.appendingPathComponent(url.lastPathComponent)
        try FileManager.default.moveItem(at: url, to: moved)
        for ending in ["png", "assets"] where FileManager.default.fileExists(atPath: base.appendingPathExtension(ending).path) {
            try FileManager.default.moveItem(at: base.appendingPathExtension(ending), to: moved.deletingPathExtension().appendingPathExtension(ending))
        }
        return moved
    }

    /// A name for a folder that nothing in `parent` takes yet: the name itself, or with 2, 3 and on after it.
    private func free(_ name: String, in parent: URL) -> String {
        let stem = name.replacingOccurrences(of: #" \d+$"#, with: "", options: .regularExpression)
        var name = name
        var count = 2
        while FileManager.default.fileExists(atPath: parent.appendingPathComponent(name).path) {
            name = "\(stem) \(count)"
            count += 1
        }
        return name
    }

    // MARK: Reading

    /// Whether a place is a folder of boards, not a board's own folder of images.
    static func isFolder(_ url: URL) -> Bool {
        var folder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &folder) && folder.boolValue && url.pathExtension != "assets"
    }

    private func contents(of place: URL) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(at: place, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        return items.filter { ($0.pathExtension == "json" || Self.isFolder($0)) && !leaving.contains($0.standardizedFileURL.path) }
    }

    private static func edited(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    private func nodes(in place: URL) -> [Node] {
        let items = contents(of: place)
        let folders = items.filter(Self.isFolder).sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { Node(url: $0, title: $0.lastPathComponent, edited: Self.edited($0), isFolder: true, children: nodes(in: $0)) }
        let boards = items.filter { !Self.isFolder($0) }
            .map { Node(url: $0, title: Titles.shared.title(of: $0), edited: Self.edited($0), isFolder: false) }
            .sorted { $0.edited > $1.edited }
        return folders + boards
    }

    private func boards(in place: URL) -> [Entry] {
        contents(of: place).flatMap { item -> [Entry] in
            if Self.isFolder(item) { return boards(in: item) }
            return [Entry(file: item, title: Titles.shared.title(of: item), edited: Self.edited(item))]
        }
    }
}
