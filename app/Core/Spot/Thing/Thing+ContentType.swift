import Foundation

extension Thing {
    public enum ContentType: String, CaseIterable, Sendable {
        case image
        case video
        case audio
        case text
        case link
        case color
        case file
        case folder
        case spot

        public var title: String {
            switch self {
            case .image: "Images"
            case .video: "Videos"
            case .audio: "Audio"
            case .text: "Texts"
            case .link: "Links"
            case .color: "Colours"
            case .file: "Files"
            case .folder: "Folders"
            case .spot: "Spots"
            }
        }

        public var example: String {
            switch self {
            case .image: "Photo.heic"
            case .video: "Trip.mov"
            case .audio: "Voice Memo.m4a"
            case .text: "Meet at noon"
            case .link: "openspot.sh"
            case .color: "#8E44AD"
            case .file: "Invoice.pdf"
            case .folder: "Projects"
            case .spot: "Agenda"
            }
        }

        public var symbol: String {
            switch self {
            case .image: "photo"
            case .video: "film"
            case .audio: "waveform"
            case .text: "text.quote"
            case .link: "link"
            case .color: "paintpalette"
            case .file: "doc"
            case .folder: "folder"
            case .spot: "square.grid.2x2"
            }
        }

        public func counts(as other: ContentType) -> Bool {
            self == other || (other == .file && Self.files.contains(self))
        }

        private static let files: Set<ContentType> = [.image, .video, .audio, .folder, .spot]

        private static let endings: [ContentType: Set<String>] = [
            .image: ["png", "jpg", "jpeg", "gif", "heic", "tiff", "webp", "bmp"],
            .video: ["mov", "mp4", "m4v"],
            .audio: ["mp3", "m4a", "wav", "aif", "aiff", "flac", "aac", "ogg", "opus", "caf"],
        ]

        public var endings: Set<String> {
            Self.endings[self] ?? []
        }

        public init?(ofPath path: String) {
            let ending = (path as NSString).pathExtension.lowercased()
            guard let type = Self.endings.first(where: { $0.value.contains(ending) })?.key else { return nil }
            self = type
        }

        init(of payload: Payload) {
            switch payload {
            case .url: self = .link
            case .text(let text): self = text.count <= HexColor.cssLimit && HexColor(css: text) != nil ? .color : .text
            case .files(let files):
                let types = Set(files.paths.map { Self(path: $0, kind: files.kind(of: $0)) })
                self = types.count == 1 ? types.first ?? .file : .file
            }
        }

        private init(path: String, kind: FileKinds.Kind?) {
            self = if (path as NSString).pathExtension.lowercased() == "spot" { .spot }
                else if kind == .folder { .folder }
                else { Self(ofPath: path) ?? .file }
        }

        var kind: Kind {
            switch self {
            case .link: .url
            case .text, .color: .text
            case .image, .video, .audio, .file, .folder, .spot: .file
            }
        }
    }
}
