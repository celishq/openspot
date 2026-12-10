import Foundation

public struct ScreenCapture: Equatable, Sendable {
    public var source: ScreenSource
    public var inputs: [ScreenInput]
    public var cursor: Bool
    public var events: String?
    public var file: String?
    public var format: PictureFormat?

    public init(source: ScreenSource = .any, inputs: [ScreenInput] = [], cursor: Bool = false, events: String? = nil, file: String? = nil, format: PictureFormat? = nil) {
        self.source = source
        self.inputs = inputs
        self.cursor = cursor
        self.events = events
        self.file = file
        self.format = format
    }

    public var isPiped: Bool {
        file == "-"
    }

    public init?(words: [String], records: Bool) {
        self.init()
        var words = words[...]
        var source: ScreenSource?
        while let word = words.popFirst() {
            let kind = ScreenSource.split(word).kind
            if word == "--cursor" {
                guard !cursor else { return nil }
                cursor = true
            } else if word == "--events", records {
                guard events == nil, let path = words.popFirst() else { return nil }
                events = path
            } else if word == "--format", !records {
                guard format == nil, let value = words.popFirst(), let found = PictureFormat(word: value) else { return nil }
                format = found
            } else if word == "-", !records {
                guard file == nil else { return nil }
                file = word
            } else if word.hasPrefix("-") {
                return nil
            } else if ScreenSource.kinds.contains(kind) {
                guard source == nil, let found = ScreenSource(word: word) else { return nil }
                source = found
            } else if ScreenInput.kinds.contains(kind) {
                guard records, let input = ScreenInput(word: word), !inputs.contains(where: { $0.kind == input.kind }) else { return nil }
                inputs.append(input)
            } else {
                guard file == nil else { return nil }
                file = word
            }
        }
        self.source = source ?? .any
    }

    public func pictureFormat() throws -> PictureFormat {
        guard let file, !isPiped else { return format ?? .png }
        let url = URL(fileURLWithPath: file)
        let named = PictureFormat(pathExtension: url.pathExtension)
        if let format, let named, format != named {
            throw SpotError.fault("Openspot cannot write a .\(format.pathExtension) picture as \(url.lastPathComponent). Name a .\(format.pathExtension) file, or leave out --format.")
        }
        return named ?? format ?? .png
    }
}
