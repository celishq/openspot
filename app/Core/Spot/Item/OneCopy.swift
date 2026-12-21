@dynamicMemberLookup
final class OneCopy<Value: Equatable & Sendable>: Equatable, Sendable {
    private let value: Value

    init(_ value: Value) {
        self.value = value
    }

    subscript<Part>(dynamicMember part: KeyPath<Value, Part>) -> Part {
        value[keyPath: part]
    }

    static func == (left: OneCopy, right: OneCopy) -> Bool {
        left === right || left.value == right.value
    }
}
