import Foundation

public struct SetupFile: Sendable {
    public struct Part: Sendable {
        public let root: String
        public let contents: Data
        public let package: Result<SpotPackage, SpotError>

        public var id: String {
            SpotID(path: root).name
        }
    }

    public static let fileExtension = "setup"

    static func isFile(_ path: String) -> Bool {
        (path as NSString).pathExtension.lowercased() == fileExtension
    }

    static let sizeLimit = 2 * SpotPackage.sizeLimit
    private static let partName = "setup.toml"
    private static let themeName = "theme.toml"
    private static let spotsName = "spots"

    public let name: String
    public let config: Config
    public let theme: String?
    public let parts: [Part]

    init(name: String, config: Config, theme: String?, packages: [SpotPackage]) throws {
        self.name = name
        self.config = config.sent
        self.theme = theme
        parts = try packages.map { package in
            guard let root = package.roots.first else { throw SpotError.fault("This file holds no spot.") }
            return Part(root: root, contents: try package.zipped(), package: .success(package))
        }
    }

    public init(contentsOf url: URL) throws {
        let unread = SpotError.failed(1, "\(url.lastPathComponent) isn't a setup, or it's damaged. Ask for the file again.")
        guard let zip = try ZipFile(contentsOf: url), zip.size <= Self.sizeLimit, zip.entries.allSatisfy({ !$0.isLink && SpotPackage.isSafe(entry: $0.path) }) else { throw unread }
        let text: (String) throws -> String? = { name in
            try zip.entries.first { $0.path == name }.map { String(decoding: try zip.contents(of: $0), as: UTF8.self) }
        }
        guard let part = try text(Self.partName) else { throw unread }
        let config = Config(document: try ConfigDocument(text: part))
        name = try SetupFolder.checked(config.setup ?? url.deletingPathExtension().lastPathComponent)
        self.config = config.sent
        theme = try text(Self.themeName)
        parts = try zip.entries.filter { $0.path.hasPrefix(Self.spotsName + "/") && $0.path.hasSuffix("." + SpotPackage.fileExtension) }.map { entry in
            let root = URL(fileURLWithPath: entry.path).lastPathComponent
            let contents = try zip.contents(of: entry)
            return Part(root: root, contents: contents, package: Self.package(contents, named: root))
        }
    }

    private static func package(_ contents: Data, named root: String) -> Result<SpotPackage, SpotError> {
        do {
            guard let zip = try ZipFile(contents) else { throw SpotError.fault("Its file is damaged.") }
            let package = try SpotPackage(opening: zip, named: root).rooted(at: root)
            _ = try package.checkedProof()
            return .success(package)
        } catch {
            return .failure(error as? SpotError ?? .fault(error.localizedDescription))
        }
    }

    func write(to url: URL) throws {
        var config = config
        config.set(setup: name)
        let files = [SpotPackage.File(path: Self.partName, isExecutable: false, contents: Data(config.text.utf8))]
            + (theme.map { [SpotPackage.File(path: Self.themeName, isExecutable: false, contents: Data($0.utf8))] } ?? [])
            + parts.map { SpotPackage.File(path: "\(Self.spotsName)/\($0.root)", isExecutable: false, contents: $0.contents) }
        let data = try ZipFile.data(of: files)
        guard data.count <= Self.sizeLimit else {
            throw SpotError.failed(1, "\(name) is over the \(Self.sizeLimit / 1_000_000) MB limit of a setup file. Leave out a large spot with `--without <spot>`.")
        }
        try data.write(to: url, options: .atomic)
    }
}
