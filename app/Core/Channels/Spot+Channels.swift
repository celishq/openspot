import Foundation

extension Spot {
    func channels(in chosen: [String: [String: String]]) -> Set<String> {
        let values = chosen[self.id] ?? [:]
        let fields = self.settings.filter { $0.parameter.type == ValueType.channels }
        return Set(fields.flatMap { field in (values[field.id] ?? "").split(separator: "\n").map { String($0) } })
    }
}
