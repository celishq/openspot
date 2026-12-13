import Foundation

extension Thing {
    static let rowKeys: Set<String> = ["url", "text", "app", "text.file"]

    init?(row item: SpotItem) {
        let value = { (key: String) in item.fields.first { $0.key == key && !$0.value.isEmpty }?.value }
        let url = value("url").map(Payload.url)
        let text = value("text").map(Payload.text)
        let file = item.file.map { Payload.files(FileKinds([$0], kinds: [$0: .file])) }
        guard let payload = url ?? text ?? file else { return nil }
        let rest = if case .text = payload { value("text.file").map(Rest.file) } else { Rest?.none }
        self.init(payload, title: item.title, app: value("app"), icon: item.picture, rest: rest)
    }
}
