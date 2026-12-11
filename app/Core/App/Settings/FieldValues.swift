import Foundation

struct FieldValues: Equatable, Sendable {
    static let hidden = "•••"

    let settings: [TextBlock.Field]
    let secrets: [String]

    init(of spot: Spot, in settings: [String: [String: String]], secrets kept: [String: String]) {
        let plain = settings[spot.id] ?? [:]
        var lines: [TextBlock.Field] = []
        var secrets: [String] = []
        for field in spot.settings {
            let value = field.isSecret ? kept[field.id] : plain[field.id].flatMap { $0.isEmpty && !field.writes ? nil : $0 } ?? field.defaultValue
            guard let value, !value.isEmpty else { continue }
            if field.isSecret {
                secrets.append(value)
                continue
            }
            let values = field.parameter.type.isList ? value.split(separator: "\n").map(String.init) : [value]
            lines.append(contentsOf: values.map { .init(key: field.id, value: $0) })
        }
        self.settings = lines
        self.secrets = secrets
    }

    func hiding(_ text: String) -> String {
        secrets.reduce(text) { $0.replacingOccurrences(of: $1, with: Self.hidden) }
    }

    func hiding(_ bytes: Data) -> Data {
        guard !secrets.isEmpty, let text = String(validating: bytes, as: UTF8.self) else { return bytes }
        return Data(hiding(text).utf8)
    }

    func hiding(_ text: String?) -> String? {
        text.map(hiding)
    }

    func hiding(_ error: Error) -> Error {
        guard !secrets.isEmpty else { return error }
        return switch error as? SpotError {
        case .failed(let code, let message, let fix): SpotError.failed(code, hiding(message), fix: fix)
        case .fault(let message): SpotError.fault(hiding(message))
        case let error?: error
        case nil: SpotError.fault(hiding(error.localizedDescription))
        }
    }
}
