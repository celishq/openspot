import Foundation

public struct ThemeFolder: Sendable {
    public static let builtInName = "Openspot"
    public static let liquidName = "Openspot Liquid"
    public static let builtInURL = Bundle.main.url(forResource: "theme", withExtension: "toml", subdirectory: "Themes/openspot.theme")

    public let url: URL
    public let builtIn: URL?
    public let config: ConfigFile
    public let macOS: Int

    public init(url: URL, builtIn: URL?, config: ConfigFile, macOS: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion) {
        self.url = url
        self.builtIn = builtIn
        self.config = config
        self.macOS = macOS
    }

    public init(config: ConfigFile, builtIn: URL? = builtInURL) {
        self.init(url: AppPlaces.themes(in: config.url.deletingLastPathComponent()), builtIn: builtIn, config: config)
    }

    public static func standard(environment: [String: String], builtIn: URL? = builtInURL) -> ThemeFolder {
        ThemeFolder(config: .standard(environment: environment), builtIn: builtIn)
    }

    public func file(of name: String) -> URL {
        folder(of: name).appendingPathComponent("theme.toml")
    }

    public func scan() -> ThemeScan {
        let own = builtIn?.deletingLastPathComponent()
        let others = own.flatMap { $0.pathExtension == "theme" ? $0 : nil }.map { own in
            Self.scanFiles(in: own.deletingLastPathComponent()).filter { $0.deletingLastPathComponent().lastPathComponent != own.lastPathComponent }
        } ?? []
        let builtIns = [(name: Self.builtInName, file: builtIn)] + others.map { file in
            let base = file.deletingLastPathComponent().deletingPathExtension().lastPathComponent
            return (name: base.prefix(1).uppercased() + base.dropFirst(), file: Optional(file))
        }
        let mine = Self.newestFirst(Self.scanFiles(in: url)).map { (name: $0.deletingLastPathComponent().deletingPathExtension().lastPathComponent, file: $0) }
        return ThemeScan(builtIns: builtIns, own: mine)
    }

    public func readInUse() -> String {
        readInUse(in: scan())
    }

    private func readInUse(in scan: ThemeScan) -> String {
        inUse(in: scan, chosen: config.read().theme)
    }

    private func inUse(in scan: ThemeScan, chosen: String?) -> String {
        chosen.flatMap { scan.find($0)?.name } ?? firstName(in: scan)
    }

    private func firstName(in scan: ThemeScan) -> String {
        guard macOS == 26 else { return Self.builtInName }
        return scan.find(Self.liquidName)?.name ?? Self.builtInName
    }

    public func read() -> Theme {
        let scan = scan()
        let chosen = config.read().theme
        let name = inUse(in: scan, chosen: chosen)
        let clashes = scan.clashes.map { "The folder \(folder(of: $0.own).path) has the name of the built-in theme \($0.builtIn), so Openspot skips it. Rename the folder." }
        let theme = clashes.reduce(Self.read(builtIn: builtIn, copy: scan.find(name)?.file)) { Theme(unreadable: $1, over: $0) }
        guard let chosen, chosen.caseInsensitiveCompare(name) != .orderedSame else { return theme }
        return Theme(unreadable: "config.toml: the theme \(chosen) is not there, so Openspot uses the theme \(name). Run `openspot theme list` to see each one.", over: theme)
    }

    public static func read(builtIn: URL?, copy: URL? = nil) -> Theme {
        guard let builtIn, let text = try? String(contentsOf: builtIn, encoding: .utf8) else {
            return Theme(unreadable: "theme.toml cannot be read. Install Openspot again.")
        }
        let theme = Theme(text: text)
        guard let copy, FileManager.default.fileExists(atPath: copy.path) else { return theme }
        guard let own = try? String(contentsOf: copy, encoding: .utf8) else {
            return Theme(unreadable: "theme.toml cannot be read at \(copy.path), so Openspot keeps the look of the app. Save it as text, or delete it.", over: theme)
        }
        let read = Theme(text: own, over: theme)
        return ThemeSurfaces(reading: copy.deletingLastPathComponent()).faults.filter { !read.faults.contains($0) }.reduce(read) { Theme(unreadable: $1, over: $0) }
    }

    public func readSurfaces() -> ThemeSurfaces {
        let scan = scan()
        return surfaces(of: scan.find(readInUse(in: scan)) ?? scan.items[0])
    }

    func surfaces(of item: ThemeScan.Item) -> ThemeSurfaces {
        guard let place = item.file?.deletingLastPathComponent(), place.pathExtension == "theme" else {
            return ThemeSurfaces(folder: folder(of: item.name), isBuiltIn: item.isBuiltIn)
        }
        return ThemeSurfaces(reading: place, isBuiltIn: item.isBuiltIn)
    }

    public func readLook() -> Look {
        Look(theme: read(), surfaces: readSurfaces())
    }

    @discardableResult
    public func use(_ name: String) throws -> String {
        let found = try find(name)
        let faults = Self.read(builtIn: builtIn, copy: found.file).faults
        guard faults.isEmpty else {
            throw SpotError.failed(1, (["The theme \(found.name) has faults, so Openspot keeps the theme \(readInUse()). Fix each line below, then run `openspot theme use \(found.name)` again."] + faults).joined(separator: "\n"))
        }
        try config.change { $0.set(theme: found.name) }
        return found.name
    }

    public func make() throws -> String {
        try make(named: "Theme", from: 2)
    }

    public func make(named base: String, from first: Int? = nil) throws -> String {
        let exact = Set(Theme.exactKinds.map(\.key))
        var section = ""
        let text = try readBuiltIn().components(separatedBy: "\n").map { line in
            let words = line.trimmingCharacters(in: .whitespaces)
            if words.hasPrefix("[") { section = words.trimmingCharacters(in: CharacterSet(charactersIn: "[]")) }
            let key = words.split(separator: "=", maxSplits: 1).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            let isExact = exact.contains(ThemeKey(section: section, key: key))
            return words.isEmpty || words.hasPrefix("#") || words.hasPrefix("[") || isExact ? line : "# " + line
        }.joined(separator: "\n")
        let name = free(base, from: first)
        try write(text, as: name)
        return try use(name)
    }

    public func duplicate(_ name: String?, uses: Bool = true) throws -> String {
        let scan = scan()
        let source = try find(name ?? readInUse(), in: scan)
        let base = source.name.replacingOccurrences(of: #" copy( \d+)?$"#, with: "", options: .regularExpression)
        let copy = free("\(base) copy", from: nil)
        try self.copy(source, as: copy)
        return uses ? try use(copy) : copy
    }

    @discardableResult
    public func rename(_ old: String, to name: String) throws -> String {
        let new = name.trimmingCharacters(in: .whitespaces)
        let scan = scan()
        let found = try find(old, in: scan)
        let source = found.name
        guard !found.isBuiltIn else {
            throw SpotError.failed(1, "The theme \(source) is built in, so it keeps its name. Run `openspot theme duplicate` to make a copy you can change.")
        }
        try check(new)
        if let taken = scan.find(new), taken.isBuiltIn { throw SpotError.failed(1, "\(taken.name) is the name of a built-in theme. Pick another name.") }
        guard source.caseInsensitiveCompare(new) == .orderedSame || scan.find(new) == nil else {
            throw SpotError.failed(1, "A theme named \(new) is already there. Pick another name.")
        }
        let isInUse = readInUse(in: scan) == source
        try FileManager.default.moveItem(at: folder(of: source), to: folder(of: new))
        if isInUse { try config.change { $0.set(theme: new) } }
        return new
    }

    @discardableResult
    public func delete(_ name: String, trash: (URL) throws -> Void = AppPlaces.systemTrash) throws -> Bool {
        let scan = scan()
        let found = try find(name, in: scan)
        guard !found.isBuiltIn else { throw SpotError.failed(1, "The theme \(found.name) is built in, so it cannot be deleted.") }
        let isInUse = readInUse(in: scan) == found.name
        if isInUse { try config.change { $0.set(theme: Self.builtInName) } }
        try trash(folder(of: found.name))
        return isInUse
    }

    public func edit(_ named: String? = nil) throws -> (file: URL, isCopy: Bool) {
        let theme = try find(named ?? readInUse(), in: scan())
        guard theme.isBuiltIn else { return (file(of: theme.name), false) }
        return (file(of: try duplicate(theme.name)), true)
    }

    public func set(_ key: ThemeKey, to text: String) throws -> (theme: String, isCopy: Bool) {
        try set([key: try Theme.value(of: text, for: key)])
    }

    public func set(_ values: [ThemeKey: ConfigDocument.Value]) throws -> (theme: String, isCopy: Bool) {
        let edited = try edit()
        try ThemeFile(url: edited.file).change { document in
            for (key, value) in values.sorted(by: { $0.key.name < $1.key.name }) {
                if let index = document.sections.firstIndex(where: { $0.name == key.section }) {
                    document.sections[index][key.key] = value
                } else {
                    document.sections.append(ConfigDocument.Table(key.section, [(key.key, value)]))
                }
            }
        }
        return (edited.file.deletingLastPathComponent().deletingPathExtension().lastPathComponent, edited.isCopy)
    }

    private func folder(of name: String) -> URL {
        url.appendingPathComponent("\(name).theme")
    }

    private static func newestFirst(_ files: [URL]) -> [URL] {
        let made = Dictionary(uniqueKeysWithValues: files.map { file in
            (file, (try? FileManager.default.attributesOfItem(atPath: file.deletingLastPathComponent().path)[.creationDate] as? Date) ?? .distantPast)
        })
        return files.sorted { made[$0] == made[$1] ? $0.path < $1.path : made[$0] ?? .distantPast > made[$1] ?? .distantPast }
    }

    private static func scanFiles(in folder: URL) -> [URL] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return folders.filter { $0.pathExtension == "theme" }.map { $0.appendingPathComponent("theme.toml") }.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func readBuiltIn() throws -> String {
        guard let builtIn, let text = try? String(contentsOf: builtIn, encoding: .utf8) else {
            throw SpotError.failed(1, "theme.toml cannot be read. Install Openspot again.")
        }
        return text
    }

    private func check(_ name: String) throws {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { throw SpotError.failed(1, "A theme needs a name, such as `Dusk`.") }
        guard !name.contains("/") else { throw SpotError.failed(1, "A theme's name cannot hold `/`. Pick a name such as `Dusk`.") }
        guard !name.hasPrefix(".") else { throw SpotError.failed(1, "A theme's name cannot start with `.`. Pick a name such as `Dusk`.") }
        guard name.rangeOfCharacter(from: .newlines) == nil else { throw SpotError.failed(1, "A theme's name cannot hold a new line. Pick a name such as `Dusk`.") }
    }

    public func find(_ name: String) throws -> ThemeScan.Item {
        try find(name, in: scan())
    }

    private func find(_ name: String, in scan: ThemeScan) throws -> ThemeScan.Item {
        try check(name)
        guard let found = scan.find(name) else {
            throw SpotError.failed(1, "There is no theme named \(name). Run `openspot theme list` to see each one.")
        }
        return found
    }

    private func free(_ base: String, from first: Int?) -> String {
        let scan = scan()
        return FreeName(base, from: first).first { scan.find($0) != nil }
    }

    private func copy(_ source: ThemeScan.Item, as name: String) throws {
        guard let file = source.file, file.deletingLastPathComponent().pathExtension == "theme" else {
            return try write(source.file.map { try String(contentsOf: $0, encoding: .utf8) } ?? readBuiltIn(), as: name)
        }
        let files = FileManager.default, from = file.deletingLastPathComponent(), to = folder(of: name)
        try files.createDirectory(at: to, withIntermediateDirectories: true)
        for part in [ThemeSurfaces.file, ThemeSurfaces.spotsFolder, ThemeSurfaces.picturesFolder] {
            let place = from.appendingPathComponent(part)
            if files.fileExists(atPath: place.path) { try files.copyItem(at: place, to: to.appendingPathComponent(part)) }
        }
    }

    private func write(_ text: String, as name: String) throws {
        let folder = folder(of: name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try text.write(to: folder.appendingPathComponent("theme.toml"), atomically: true, encoding: .utf8)
    }
}
