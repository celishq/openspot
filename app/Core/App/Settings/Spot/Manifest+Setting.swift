import Foundation

extension Manifest {
    public struct Setting: Equatable, Sendable {
        static let table = "settings"

        public let parameter: Parameter

        init(_ parameter: Parameter) {
            self.parameter = parameter
        }

        init(id: String) {
            parameter = Parameter(name: id, type: ValueType(.text), isRequired: false)
        }

        public var id: String {
            parameter.name
        }

        public var title: String {
            parameter.title ?? id.prefix(1).uppercased() + id.dropFirst()
        }

        public var icon: String? {
            parameter.icon
        }

        public var options: [String] {
            parameter.options
        }

        public var defaultValue: String? {
            parameter.defaultValue
        }

        public var writes: Bool {
            parameter.writes
        }

        public var isSecret: Bool {
            parameter.type == ValueType(.secret)
        }

        func refusal(settingIn spot: String, by context: CallContext) -> String? {
            if isSecret { return Self.secretRefusal(id, of: spot) }
            if parameter.type == ValueType.channels, context.spot != nil { return "Only you pick the channels of \(spot). Open the Settings of \(spot), and add a channel under its row." }
            return writes && context.spot != nil ? "Only you choose the folders that \(spot) writes to. Open the Settings of \(spot), and add a folder under its row." : nil
        }

        func fault(settingTo value: String) -> String? {
            guard !value.isEmpty, parameter.type != ValueType.items else { return nil }
            return parameter.fault(in: values(of: value).map { writes ? NSString(string: $0).expandingTildeInPath : $0 })
        }

        func values(of value: String) -> [String] {
            parameter.type.isList ? value.split(separator: "\n").map(String.init) : [value]
        }

        static func secretRefusal(_ id: String, of spot: String) -> String {
            "Openspot keeps `\(id)` of \(spot) as a secret, so only its own form changes it. Open the Settings of \(spot), and press Return on its row."
        }

        var section: String {
            "[\(Self.table)] \(id)"
        }

        static func isKey(_ id: String) -> Bool {
            !id.isEmpty && !id.contains(where: \.isWhitespace)
        }
    }
}
