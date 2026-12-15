extension TextBlock {
    static let dataPrefix = "data."

    var carried: [Field] {
        fields.filter { $0.key.hasPrefix(Self.dataPrefix) }.map { .init(key: "openspot.item.\($0.key)", value: $0.value) }
    }
}
