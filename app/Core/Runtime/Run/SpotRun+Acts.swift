import Foundation

extension SpotRun {
    public func set(_ part: SpotPart, to value: String) {
        guard let generation = panel?.set(value, of: part.id) else { return }
        if part.isEditable { editing = part.id }
        let key = Self.key(part: part.id)
        if let older = running(key) { stop(older) }
        let keeping = part.isEditable ? part.id : nil
        let handler = part.act?.word ?? part.id
        let send: () -> Void = { [weak self] in self?.change(handler, to: value, key: key, generation: generation, keeping: keeping, showsAfter: true) }
        switch part.control {
        case .text:
            typedChanges[key] = send
            after(Self.textPause, key: key) { [weak self] in self?.typedChanges.removeValue(forKey: key)?() }
        case .slider: after(Self.sliderPause, key: key, send)
        default:
            pauses[key]?.cancel()
            send()
        }
    }

    func sendTypedNow() {
        let waiting = typedChanges
        typedChanges = [:]
        waiting.values.forEach { $0() }
    }

    public var isCardRunning: Bool {
        running(Self.cardKey) != nil
    }

    public var cardAct: ScriptCall? {
        shown(Self.cardKey)
    }

    public func act(of part: SpotPart) -> ScriptCall? {
        shown(Self.key(part: part.id))
    }

    public func act(of row: ActionMenu.Row, item: SpotItem?) -> ScriptCall? {
        if let action = row.action { return shown(Self.key(of: acting(action, item: item))) }
        return shown(item.map { Self.key(of: picking($0)) } ?? Self.cardKey)
    }

    public var shownState: SpotState {
        showing(state)
    }

    public var shownCardState: SpotState {
        showing(cardState)
    }

    func showing(_ state: SpotState) -> SpotState {
        guard let call = acts.first else { return state }
        return state.showing(title: call.status?.title, detail: call.status?.detail)
    }

    public var sheetState: SpotState {
        if page.route == nil, let answerHeader { return shownState.showing(title: answerHeader.title, detail: answerHeader.detail, icon: answerHeader.icon) }
        return page.route == nil ? shownState.showing(title: page.title, detail: nil) : shownState
    }

    func setCardPart(_ id: String, to value: String) {
        state = state.setting(value, of: id)
        act(Self.setting(id, to: value), key: Self.key(part: id))
    }

    public func setLevel(_ value: Double) {
        let next = state.withLevel(value)
        guard next.level != state.level else { return }
        state = next
        if let older = running(Self.levelKey) { stop(older) }
        after(Self.sliderPause, key: Self.levelKey) { [weak self] in
            guard let self else { return }
            act(Self.level(state.level ?? 0, of: state.control ?? ""), key: Self.levelKey)
        }
    }

    public func type(_ text: String) {
        typed = text
        if list.holdsItems { search(text) }
        show(need: .change)
    }

    public func stop(_ call: ScriptCall) {
        call.stop()
        forget(call)
        link.stop(call)
    }

    static let valueInput = "openspot.value"
    nonisolated static let itemInput = "openspot.item"
    nonisolated static let itemsInput = "openspot.items"

    static func key(part id: String) -> String {
        "part:\(id)"
    }

    static func key(call handler: String, item: String? = nil) -> String {
        "call:\(([handler] + (item.map { [$0] } ?? [])).joined(separator: "\n"))"
    }

    func shown(_ key: String) -> ScriptCall? {
        acts.first { $0.key == key }
    }

    func running(_ key: String) -> ScriptCall? {
        calls.first { $0.key == key }
    }

    func after(_ pause: Duration, key: String, _ work: @escaping () -> Void) {
        pauses[key]?.cancel()
        pauses[key] = Task { [weak self, sleep = runs.clock.sleep] in
            try? await sleep(pause, pause / 10)
            guard !Task.isCancelled else { return }
            self?.pauses[key] = nil
            work()
        }
    }

    func change(_ id: String, to value: String?, carrying carried: [TextBlock.Field] = [], key: String, generation: Int, keeping: String?, showsAfter: Bool) {
        guard let inputs = panel?.inputs else { return }
        let message = Message(id, inputs: inputs + (value.map { [TextBlock.Field(key: Self.valueInput, value: $0)] } ?? []) + carried)
        act(message, key: key, as: Act(generation: generation, keeping: keeping, showsAfter: showsAfter))
    }

    static func setting(_ id: String, to value: String) -> Message {
        Message(id, inputs: [.init(key: valueInput, value: value)])
    }

    static func toggling(_ state: SpotState) -> Message {
        setting(state.control ?? "", to: (state.on ?? false) ? "false" : "true")
    }

    static func level(_ value: Double, of control: String) -> Message {
        setting(control, to: String(Int(value.rounded())))
    }

    func dropPicked(by message: Message) {
        let acted = Set(message.inputs.lazy.filter { $0.key == Self.itemsInput }.map(\.value))
        if !acted.isEmpty { list.drop(picked: acted) }
    }

    static func key(of message: Message) -> String {
        key(call: message.handler, item: message.inputs.first { $0.key == itemInput }?.value)
    }

    @discardableResult
    func act(_ message: Message, key: String, as act: Act = Act(), pipe: CallPipe? = nil) -> Bool {
        expireAnswer()
        var act = act
        act.started = runs.clock.now()
        let isSent = send(Call(message: message, key: key, purpose: .act(act), pipe: pipe))
        if isSent, let call = calls.last(where: { $0.key == key }) { startWaitToast(of: call, for: act.press) }
        return isSent
    }
}
