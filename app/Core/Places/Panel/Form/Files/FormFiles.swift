import Foundation

public struct FormFiles: Equatable, Sendable {
    private var byField: [String: [FormFile]] = [:]

    private var all: some Sequence<FormFile> {
        byField.values.joined()
    }

    public var height: CGFloat {
        all.reduce(0) { $0 + SpotTokens.formFileHeight($1) + SpotTokens.formLabelGap }
    }

    var failed: FormFile? {
        all.first { $0.failure != nil }
    }

    var isSending: Bool {
        all.contains { $0.state == .coming }
    }

    public func of(_ field: String) -> [FormFile] {
        byField[field] ?? []
    }

    func texts(of field: String) -> [String] {
        of(field).compactMap(\.text)
    }

    func found(_ id: FormFile.ID) -> (field: String, file: FormFile)? {
        byField.lazy.compactMap { field, files in files.first { $0.id == id }.map { (field, $0) } }.first
    }

    mutating func add(_ new: [FormFile], to field: ItemForm.Field) -> (added: [FormFile], gone: [FormFile.ID]) {
        let old = of(field.name)
        if field.isMany {
            byField[field.name] = old + new
            return (new, [])
        }
        guard let first = new.first else { return ([], []) }
        byField[field.name] = [first]
        return ([first], old.map(\.id))
    }

    mutating func remove(_ id: FormFile.ID) {
        change(id) { _ in nil }
    }

    mutating func replace(_ id: FormFile.ID, with file: FormFile) {
        change(id) { _ in file }
    }

    mutating func note(_ state: FormFile.State, of id: FormFile.ID) {
        change(id) { file in
            var file = file
            file.state = state
            return file
        }
    }

    private mutating func change(_ id: FormFile.ID, _ work: (FormFile) -> FormFile?) {
        guard let field = found(id)?.field else { return }
        byField[field] = of(field).compactMap { $0.id == id ? work($0) : $0 }
    }
}
