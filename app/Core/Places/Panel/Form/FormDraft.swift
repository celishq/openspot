import Foundation

public struct FormDraft: Equatable, Sendable {
    public let form: ItemForm
    public private(set) var values: [String: String]
    public private(set) var choices: ItemList?
    public private(set) var focus: FormFocus
    public private(set) var picking: String?
    public private(set) var picked: [String: Set<String>] = [:]
    public private(set) var menuTitles: [String: String] = [:]
    public private(set) var files: [String: [FormFile]] = [:]

    public init(form: ItemForm, prefill: String = "") {
        self.form = form
        focus = FormFocus(form: form)
        var values: [String: String] = [:]
        for field in form.fields { values[field.name] = field.value ?? "" }
        if form.soleChoice == nil {
            for field in form.fields where field.type == .choice {
                guard let picks = field.picks else { continue }
                values[field.name] = field.options.map(\.id).filter(picks.contains).joined(separator: "\n")
            }
        }
        if let first = form.fields.first(where: { $0.type == .text }), values[first.name]?.isEmpty == true { values[first.name] = prefill }
        self.values = values
        for field in form.fields where field.type == .choice { retitle(field) }
        if let choice = form.soleChoice {
            if let picks = choice.picks { picked[choice.name] = Set(picks) }
            open(choice, at: values[choice.name] ?? "")
        }
    }

    public init(form: ItemForm, after draft: FormDraft) {
        self.init(form: form)
        if let kept = focus.valid(draft.focus.at), kept != .save { focus.move(to: kept) }
        search(draft.choices?.query ?? "")
        if let run = draft.choices?.selectedItem?.run, choices?.shown.contains(where: { $0.run == run }) == true { choose(run) }
    }

    public var isWhole: Bool {
        form.soleChoice != nil
    }

    public var isMultiple: Bool {
        form.soleChoice?.picks != nil
    }

    public var pickedField: ItemForm.Field? {
        form.fields.first { $0.name == picking }
    }

    public var focusedField: ItemForm.Field? {
        form.fields.first { .field($0.name) == focus.at }
    }

    public var returnAct: FormAct? {
        if let field = pickedField {
            if isWhole { return isMultiple ? .select : .save }
            return field.picks == nil ? .choose : .tick
        }
        switch focusedField?.type {
        case .choice: return focusedField?.options.isEmpty == false ? .choose : .save
        case .switch: return .turn
        case .file: return .choose
        case .text, .secret: return focus.stops.count > 2 ? .next : .save
        case .multiline: return nil
        default: return .save
        }
    }

    public var escapeWords: String {
        if isMultiple || pickedField?.picks != nil || form.isReadOnly { return "Done" }
        return picking != nil && !isWhole ? "Back" : "Cancel"
    }

    public mutating func press(_ act: FormAct) -> Bool {
        switch act {
        case .choose where picking != nil, .tick: takePick()
        case .choose: pick()
        case .turn: _ = turn(by: 1)
        case .next: focus.move(to: focus.moved(by: 1))
        case .select, .save: return true
        }
        return false
    }

    public mutating func tap(_ id: String) -> Bool {
        choose(id)
        if isWhole { return true }
        takePick()
        return false
    }

    public mutating func escape() -> Bool {
        if choices?.query.isEmpty == false {
            search("")
        } else if picking != nil, !isWhole {
            picking = nil
            choices = nil
        } else {
            return true
        }
        return false
    }

    public mutating func step(by step: Int) -> Bool {
        if choices != nil {
            choices?.move(by: step)
            takeChoice()
            return true
        }
        guard focusedField?.type != .multiline else { return false }
        focus.move(to: focus.moved(by: step))
        return true
    }

    public mutating func jump(by step: Int) -> Bool {
        guard choices == nil else { return false }
        focus.move(to: focus.moved(by: step * focus.stops.count))
        return true
    }

    public mutating func turn(by step: Int) -> Bool {
        guard choices == nil, let field = focusedField else { return false }
        switch field.type {
        case .choice where field.picks == nil:
            let ids = field.options.map(\.id)
            guard !ids.isEmpty else { return false }
            let now = ids.firstIndex(of: values[field.name] ?? "") ?? (step > 0 ? -1 : ids.count)
            let next = ids[min(max(now + step, 0), ids.count - 1)]
            if values[field.name] != next { set(next, for: field.name) }
            return true
        case .switch:
            values[field.name] = values[field.name] == "true" ? "false" : "true"
            return true
        default:
            return false
        }
    }

    public mutating func focus(on stop: FormStop?) {
        focus.move(to: stop)
    }

    public mutating func search(_ text: String) {
        guard choices?.search(text) == true else { return }
        takeChoice()
    }

    public var picksAll: Bool {
        guard let choice = form.soleChoice, let picks = choice.picks else { return false }
        return choice.options.allSatisfy { picks.contains($0.id) }
    }

    public func togglingAll() -> FormDraft? {
        guard let choice = form.soleChoice, let picks = choice.picks, !choice.options.isEmpty else { return nil }
        let ids = choice.options.map(\.id)
        let rest = ids.filter { !picks.contains($0) }
        var draft = self
        draft.values[choice.name] = (rest.isEmpty ? ids : rest).joined(separator: "\n")
        return draft
    }

    public mutating func choose(_ id: String) {
        choices?.select(run: id)
        takeChoice()
    }

    public func picks(of field: ItemForm.Field) -> [String] {
        (values[field.name] ?? "").split(separator: "\n").map(String.init)
    }

    public func picking(_ id: String, _ isOn: Bool, in field: ItemForm.Field) -> String {
        let now = picked[field.name] ?? []
        return field.options.map(\.id).filter { $0 == id ? isOn : now.contains($0) }.joined(separator: "\n")
    }

    public mutating func set(_ text: String, for name: String) {
        values[name] = text
        if let field = form.fields.first(where: { $0.name == name && $0.type == .choice }) { retitle(field) }
    }

    public var fileRows: Int {
        files.values.reduce(0) { $0 + $1.count }
    }

    public var failedFile: FormFile? {
        files.values.joined().first { $0.failure != nil }
    }

    public var isSending: Bool {
        files.values.joined().contains { $0.state == .coming }
    }

    var fileField: ItemForm.Field? {
        focusedField?.type == .file ? focusedField : form.fields.first { $0.type == .file && !$0.isReadOnly }
    }

    func file(_ id: FormFile.ID) -> (field: String, file: FormFile)? {
        files.lazy.compactMap { field, files in files.first { $0.id == id }.map { (field, $0) } }.first
    }

    mutating func add(_ new: [FormFile], to name: String) -> (added: [FormFile], gone: [FormFile.ID]) {
        guard let field = form.fields.first(where: { $0.name == name && $0.type == .file }) else { return ([], []) }
        let old = files[name] ?? []
        let added = field.isMany ? new : Array(new.prefix(1))
        take(field.isMany ? old + added : added, for: name)
        return (added, field.isMany ? [] : old.map(\.id))
    }

    mutating func remove(file id: FormFile.ID) {
        guard let (field, _) = file(id) else { return }
        take((files[field] ?? []).filter { $0.id != id }, for: field)
    }

    mutating func replace(file id: FormFile.ID, with file: FormFile) -> Bool {
        guard let (field, _) = self.file(id) else { return false }
        take((files[field] ?? []).map { $0.id == id ? file : $0 }, for: field)
        return true
    }

    mutating func note(_ state: FormFile.State, of id: FormFile.ID) {
        guard var (field, file) = file(id) else { return }
        file.state = state
        take((files[field] ?? []).map { $0.id == id ? file : $0 }, for: field)
    }

    private mutating func take(_ files: [FormFile], for name: String) {
        self.files[name] = files.isEmpty ? nil : files
        values[name] = files.compactMap(\.text).joined(separator: "\n")
    }

    public var missing: ItemForm.Field? {
        form.fields.first { field in
            field.required == true && (values[field.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public var inputs: [TextBlock.Field] {
        values.sorted { $0.key < $1.key }.flatMap { name, value in
            let texts = files[name]?.compactMap(\.text) ?? []
            return (texts.isEmpty ? [value] : texts).map { TextBlock.Field(key: name, value: $0) }
        }
    }

    private mutating func takeChoice() {
        guard isWhole, let field = pickedField, let id = choices?.selectedItem?.run else { return }
        values[field.name] = id
    }

    private mutating func pick() {
        guard let field = focusedField, field.type == .choice, let first = field.options.first else { return }
        open(field, at: field.picks == nil ? values[field.name] ?? "" : first.id)
    }

    private mutating func open(_ field: ItemForm.Field, at id: String) {
        picking = field.name
        choices = list(of: field)
        choices?.select(run: id)
    }

    private mutating func takePick() {
        guard let field = pickedField, let id = choices?.selectedItem?.run else { return }
        guard field.picks != nil else {
            set(id, for: field.name)
            picking = nil
            choices = nil
            return
        }
        set(picking(id, picked[field.name]?.contains(id) != true, in: field), for: field.name)
        let query = choices?.query ?? ""
        open(field, at: id)
        choices?.search(query)
        choices?.select(run: id)
    }

    private mutating func retitle(_ field: ItemForm.Field) {
        if field.picks != nil {
            let picks = Set(picks(of: field))
            picked[field.name] = picks
            let titles = field.options.filter { picks.contains($0.id) }.map(\.title)
            menuTitles[field.name] = titles.isEmpty ? (field.placeholder ?? "None") : titles.joined(separator: ", ")
        } else {
            menuTitles[field.name] = field.options.first { $0.id == values[field.name] }?.title ?? field.placeholder ?? field.label
        }
    }

    private func list(of field: ItemForm.Field) -> ItemList {
        let picks = picked[field.name]
        return ItemList(items: field.options.map { option in
            SpotItem(title: option.title, run: option.id, picture: option.icon, isOn: picks?.contains(option.id) ?? (option.id == values[field.name]))
        })
    }
}
