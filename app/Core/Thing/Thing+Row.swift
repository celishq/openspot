import Foundation

extension Thing {
    static let rowKeys: Set<String> = ["type", "url", "text", "app", "text.file"]

    init?(row item: SpotItem) {
        let value = { (key: String) in item.fields.first { $0.key == key && !$0.value.isEmpty }?.value }
        let type = value("type").flatMap(ContentType.init(rawValue:))
        let url = value("url").map(Payload.url)
        let text = value("text").map(Payload.text)
        let file = item.file.map { Payload.files(FileKinds([$0], kinds: [$0: type == .folder || type == .spot ? .folder : .file])) }
        let declared: Payload? = switch type?.kind {
        case .url: url
        case .text: text
        case .file: file
        case nil: nil
        }
        let ordered = [declared, url, text, file]
        guard let payload = ordered.lazy.compactMap({ $0 }).first else { return nil }
        let rest = if case .text = payload { value("text.file").map(Rest.file) } else { Rest?.none }
        self.init(payload, type: type, title: item.title, app: value("app"), icon: item.picture, rest: rest)
    }
}
