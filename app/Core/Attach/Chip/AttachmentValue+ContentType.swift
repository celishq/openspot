import Foundation

extension AttachmentValue {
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

        public func counts(as other: ContentType) -> Bool {
            self == other || (other == .file && Self.files.contains(self))
        }

        private static let files: Set<ContentType> = [.image, .video, .audio, .folder, .spot]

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
            let ending = (path as NSString).pathExtension.lowercased()
            self = if ending == "spot" { .spot }
                else if kind == .folder { .folder }
                else if Peek.pictureKinds.contains(ending) { .image }
                else if Icon.videos.contains(ending) { .video }
                else if AttachmentDetails.audioKinds.contains(ending) { .audio }
                else { .file }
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
