public struct ChopFile: Hashable, Sendable {
    public let path: String
    let stamp: String

    init(path: String, stamp: String = "") {
        self.path = path
        self.stamp = stamp
    }

    init?(foundAt path: String) {
        let stamp = FileStamp(entryAt: path)
        guard stamp != FileStamp([]) else { return nil }
        self.init(path: path, stamp: stamp.version)
    }
}
