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
        case .text: after(Self.textPause, key: key, send)
        case .slider: after(Self.sliderPause, key: key, send)
        default:
            pauses[key]?.cancel()
            send()
        }
    }

    @discardableResult
    public func press(_ part: SpotPart, closes: Bool = false, ended: @escaping @MainActor () -> Void = {}) -> Bool {
        let key = Self.key(part: part.id)
        if let running = running(key) {
            pressAgain(running)
            ended()
            return true
        }
        guard let generation = panel?.advance() else { return false }
        editing = nil
        if let act = part.act, case .commands = act {
            perform(act)
            ended()
            return true
        }
        guard !closes else {
            close(on: Message(part.act?.word ?? part.id, inputs: (panel?.inputs ?? []) + part.carried), key: key, showsAfter: false, ended: ended)
            return true
        }
        change(part.act?.word ?? part.id, to: nil, carrying: part.carried, key: key, generation: generation, keeping: nil, showsAfter: part.after == .stay)
        return true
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

    private func showing(_ state: SpotState) -> SpotState {
        guard let call = acts.first else { return state }
        return state.showing(title: call.status?.title, detail: call.status?.detail)
    }

    public var sheetState: SpotState {
        if page.route == nil, let answerHeader { return shownState.showing(title: answerHeader.title, detail: answerHeader.detail, icon: answerHeader.icon) }
        return page.route == nil ? shownState.showing(title: page.title, detail: nil) : shownState
    }

    public func pressCard() {
        if let running = running(Self.cardKey) { return pressAgain(running) }
        guard spot.kind == .toggle else {
            act(Message(ScriptEntry.press.name), key: Self.cardKey)
            return
        }
        let before = state
        let message = Self.toggling(state)
        state = state.switched(on: !(state.on ?? false))
        act(message, key: Self.cardKey, as: Act(undo: before))
    }

    public func pressCardPart(_ id: String) {
        let node = state.face.node(id)
        if let act = node?.part?.act, case .commands = act { return perform(act) }
        act(Message(node?.part?.act?.word ?? id, inputs: stackPageInputs + (node?.block.carried ?? [])), key: Self.key(part: id))
    }

    public func setCardPart(_ id: String, to value: String) {
        state = state.setting(value, of: id)
        act(Self.setting(id, to: value), key: Self.key(part: id))
    }

    @discardableResult
    public func drop(_ value: Thing, as name: String? = nil) -> Bool {
        guard let offer = spot.dropActions(value).first(where: { name == nil || $0.name == name }) else { return false }
        waitingFiles.append((offer.message(for: value), offer.takesPipe ? pipe(for: offer, stream: value.stream) : nil))
        startWaitingFiles()
        return true
    }

    public func dragged(_ items: [SpotItem]) {
        guard !items.isEmpty else { return }
        waitingFiles.append((ScriptEntry.drag.message(items.map(\.run)), nil))
        startWaitingFiles()
    }

    func startWaitingFiles() {
        guard !waitingFiles.isEmpty, !calls.contains(where: { $0.kind == .work }) else { return }
        let (message, pipe) = waitingFiles.removeFirst()
        act(message, key: Self.cardKey, as: Act(ended: pipe?.ended), pipe: pipe)
    }

    public func pressKey(_ call: String, values: [String] = [], closes: Bool = false) {
        let held = scriptMode.keepsState ? calls.count { $0.key == Self.globalKey } : 0
        if waitingKeys.count + held < Self.waitingLimit {
            waitingKeys.append((Message(call, inputs: values.map { .init(key: Self.valueInput, value: $0) }), closes))
        } else if held > 0 {
            onReport(.toast("\(spot.name) is still busy with \(Self.waitingLimit) presses, so Openspot dropped this one. Wait for one to end, then press again."))
        }
        startWaitingKey()
    }

    func trigger(_ message: Message, key: String, install: InstallGrant? = nil, isPressed: Bool = false, chain: [String] = [], ended: ((ScriptCall.End) -> Void)? = nil) {
        if !send(Call(message: message, key: key, purpose: .act(Act(showsAfter: false, ended: ended)), chain: chain, isPressed: isPressed, install: install)) { ended?(.stopped) }
    }

    func startWaitingKey() {
        while !waitingKeys.isEmpty, scriptMode.keepsState || running(Self.globalKey) == nil {
            let (message, closes) = waitingKeys.removeFirst()
            act(message, key: Self.globalKey, as: Act(closes: closes))
        }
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

    public func pick(_ item: SpotItem) {
        if let act = item.act, case .commands = act { return perform(act) }
        press(picking(item))
    }

    func pick(_ item: SpotItem, ended: @escaping @MainActor () -> Void) {
        if let act = item.act, case .commands = act {
            perform(act)
            return ended()
        }
        close(on: picking(item), ended: ended)
    }

    func start(_ action: CommandAction, item: SpotItem?, ended: @escaping @MainActor () -> Void) {
        close(on: acting(action, item: item), ended: ended)
    }

    private func close(on message: Message, key: String? = nil, showsAfter: Bool = true, ended: @escaping @MainActor () -> Void) {
        let key = key ?? Self.key(of: message)
        if let running = running(key) {
            pressAgain(running)
            return ended()
        }
        holdsPictures = runs.isPanelOpen
        waits[key] = ended
        guard !act(message, key: key, as: Act(showsAfter: showsAfter, ended: { [weak self] _ in self?.endWait(key) }, closes: true)) else { return }
        endWait(key)
        showHeld()
    }

    private func endWait(_ key: String) {
        waits.removeValue(forKey: key)?()
    }

    func endWaits() {
        waits.keys.forEach(endWait)
    }

    public func pick(_ item: SpotItem, then answered: @escaping @MainActor (CallAnswer) -> Void) {
        if let act = item.act, case .commands = act {
            perform(act)
            return answered(.done)
        }
        press(picking(item), then: answered)
    }

    private func perform(_ act: PeekAct) {
        act.perform(on: runs.api, by: spot) { [weak self] in self?.failure = $0 }
    }

    public func answer(toPick item: SpotItem) async -> CallAnswer {
        await answer(toPress: picking(item))
    }

    private func picking(_ item: SpotItem) -> Message {
        guard item.isToggle else {
            let message = ScriptEntry.press.message([item.run], then: item.carried)
            return item.act?.word.map { Message($0, inputs: message.inputs) } ?? message
        }
        var message = Self.setting(item.switchID ?? item.run, to: item.isOn ? "false" : "true")
        message.inputs += item.carried
        return message
    }

    private func acting(_ action: CommandAction, item: SpotItem?) -> Message {
        let inputs = item.map { [TextBlock.Field(key: Self.itemInput, value: $0.run)] + $0.carried } ?? []
        return Message(action.callName, inputs: inputs + action.carried)
    }

    public func answer(to action: CommandAction, item: SpotItem?) async -> CallAnswer {
        await answer(toPress: acting(action, item: item))
    }

    private func answer(toPress message: Message) async -> CallAnswer {
        await withCheckedContinuation { waiting in
            press(message) { waiting.resume(returning: $0) }
        }
    }

    private func press(_ message: Message, then answered: @escaping @MainActor (CallAnswer) -> Void) {
        let key = Self.key(of: message)
        if let running = running(key) {
            pressAgain(running)
            return answered(.stopped)
        }
        expireAnswer()
        let first = FirstFrame { answered((try? $0.get()) ?? .stopped) }
        if !send(Call(message: message, key: key, purpose: .act(Act(first: first, started: runs.clock.now())))) {
            first.end(.stopped)
        }
    }

    public func set(_ item: SpotItem, to value: String) {
        press(Self.setting(item.run, to: value))
    }

    public func run(_ action: CommandAction, item: SpotItem?, ended: (() -> Void)? = nil) {
        press(acting(action, item: item), ended: ended)
    }

    func run(_ offer: TakingAction, with value: Thing, stream: (any ByteStream)? = nil) {
        guard offer.takesPipe else { return press(offer.message(for: value)) }
        press(offer.message(for: value), pipe: pipe(for: offer, stream: stream ?? value.stream))
    }

    func take(subject value: Thing, of offer: TakingAction, stream: (any ByteStream)?) {
        take(subject: offer.message(for: value).inputs)
        guard offer.takesPipe else { return }
        subjectPipe = (offer.name, pipe(for: offer, stream: stream ?? value.stream))
    }

    private func pipe(for offer: TakingAction, stream: any ByteStream) -> CallPipe {
        let copy = offer.pipesOut ? ClipboardOutput() : nil
        let board = runs.api?.mac.clipboard
        return CallPipe(input: stream, output: copy?.output) { end in
            if case .ended = end { copy?.copy(to: board) }
        }
    }

    func pickAttachment(over front: String?, ended: @escaping (ScriptCall.End) -> Void) {
        let event = ShowEvent.event(EventName.attachmentPick, value: front)
        let message = event.message()
        stopPick()
        send(Call(message: message, key: Self.key(of: message), limit: runs.attachLimit, event: event, purpose: .act(Act(showsAfter: false, ended: ended, started: runs.clock.now(), tells: false))))
    }

    func stopPick() {
        if let pick = running(Self.key(call: EventName.attachmentPick, item: nil)) { stop(pick) }
    }

    public func change(setting name: String) async throws -> CallAnswer {
        let message = ScriptEntry.settingChange.message([name])
        guard let key = freeKey(EventName.settingChange, item: name), let output = try await answer(to: message, key: key) else { return .stopped }
        if let form = Self.form(in: output) { return .form(form) }
        show(need: .change)
        return .done
    }

    func change(action: CommandAction, item: SpotItem?) async throws -> CallAnswer {
        var message = acting(action, item: item)
        if let value = item.flatMap({ try? spot.action($0.run) })?.value { message.inputs.append(.init(key: Self.valueInput, value: value)) }
        guard let key = freeKey(message.handler, item: item?.run) else { return .stopped }
        return try await withCheckedThrowingContinuation { waiting in
            let first = FirstFrame { waiting.resume(with: $0) }
            if !send(Call(message: message, key: key, purpose: .act(Act(first: first, started: runs.clock.now())))) { first.end(.stopped) }
        }
    }

    public func launch(_ action: CommandAction, search: SearchQuery, onCard: Bool = false) async throws -> CallAnswer {
        let call = action.callName
        guard let key = freeKey(call, onCard: onCard) else { return .stopped }
        expireAnswer()
        let typed = try? spot.action(action.callName)
        let word: String? = if case .word(let name) = action.kind { name } else { nil }
        var message = word.map { ScriptEntry.command.message([$0], [search.text]) }
            ?? typed?.textInput.map { Message(call, inputs: [.init(key: $0.name, value: search.text)]) }
            ?? Message(call)
        message.inputs += action.carried
        return try await withCheckedThrowingContinuation { waiting in
            let first = FirstFrame { waiting.resume(with: $0) }
            if !send(Call(message: message, key: key, purpose: .act(Act(first: first, started: runs.clock.now())))) { first.end(.stopped) }
        }
    }

    public func type(_ text: String) {
        typed = text
        if list.holdsItems { search(text) }
        show(need: .change)
    }

    public func submit(_ action: CommandAction, item: SpotItem?, draft: FormDraft) async throws -> CallAnswer {
        let word: String? = if case .word(let name) = action.kind, draft.form.action == nil { name } else { nil }
        let call = draft.form.action ?? (word == nil ? action.callName : ScriptEntry.command.name)
        guard let key = freeKey(call, item: word == nil ? item?.run : nil, pastAnswered: true) else { return .stopped }
        let message = word.map { ScriptEntry.command.message([$0], then: draft.inputs) }
            ?? Message(call, inputs: draft.inputs + (item.map { [TextBlock.Field(key: Self.itemInput, value: $0.run)] } ?? []))
        let pipe = subjectPipe.flatMap { word == nil && $0.action == call ? $0.pipe : nil }
        if pipe != nil { subjectPipe = nil }
        guard !scriptMode.keepsState else {
            act(message, key: key, as: Act(ended: pipe?.ended), pipe: pipe)
            return .done
        }
        guard let output = try await answer(to: message, key: key, pipe: pipe) else { return .stopped }
        pipe?.ended?(.ended)
        if let form = Self.form(in: output) {
            if draft.isMultiple { show(need: .change) }
            return .form(form)
        }
        show(selecting: output.select, need: .change)
        return .done
    }

    private func freeKey(_ call: String, item: String? = nil, onCard: Bool = false, pastAnswered: Bool = false) -> String? {
        let key = onCard ? Self.cardKey : Self.key(call: call, item: item)
        guard let running = calls.first(where: { $0.key == key && !(pastAnswered && $0.heard > 0) }) else { return key }
        stopPressed(running)
        return nil
    }

    private static func form(in output: Frame) -> ItemForm? {
        ItemForm(output: output).flatMap { $0.fields.isEmpty ? nil : $0 }
    }

    public func stop(_ call: ScriptCall) {
        call.stop()
        forget(call)
        link.stop(call)
    }

    private func pressAgain(_ call: ScriptCall) {
        guard scriptMode.keepsState else { return stopPressed(call) }
        guard runs.clock.now().timeIntervalSince(call.started) >= Self.pressPause else { return }
        let heard = call.heard
        call.halt()
        after(.seconds(runs.stopPause), key: "stop:\(call.key)") { [weak self] in
            guard let self, call.heard == heard, calls.contains(where: { $0 === call }) else { return }
            stop(call)
        }
    }

    private func stopPressed(_ call: ScriptCall) {
        if runs.clock.now().timeIntervalSince(call.started) >= Self.pressPause { stop(call) }
    }

    static let valueInput = "openspot.value"
    static let itemInput = "openspot.item"

    private static func key(part id: String) -> String {
        "part:\(id)"
    }

    private static func key(call handler: String, item: String? = nil) -> String {
        "call:\(([handler] + (item.map { [$0] } ?? [])).joined(separator: "\n"))"
    }

    private func shown(_ key: String) -> ScriptCall? {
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

    private func change(_ id: String, to value: String?, carrying carried: [TextBlock.Field] = [], key: String, generation: Int, keeping: String?, showsAfter: Bool) {
        guard let inputs = panel?.inputs else { return }
        let message = Message(id, inputs: inputs + (value.map { [TextBlock.Field(key: Self.valueInput, value: $0)] } ?? []) + carried)
        act(message, key: key, as: Act(generation: generation, keeping: keeping, showsAfter: showsAfter))
    }

    private static func setting(_ id: String, to value: String) -> Message {
        Message(id, inputs: [.init(key: valueInput, value: value)])
    }

    static func toggling(_ state: SpotState) -> Message {
        setting(state.control ?? "", to: (state.on ?? false) ? "false" : "true")
    }

    static func level(_ value: Double, of control: String) -> Message {
        setting(control, to: String(Int(value.rounded())))
    }

    private static func key(of message: Message) -> String {
        key(call: message.handler, item: message.inputs.first { $0.key == itemInput }?.value)
    }

    private func press(_ message: Message, ended: (() -> Void)? = nil, pipe: CallPipe? = nil) {
        let key = Self.key(of: message)
        if let running = running(key) { return pressAgain(running) }
        act(message, key: key, as: Act(ended: pipe?.ended ?? ended.map { ended in { _ in ended() } }), pipe: pipe)
    }

    @discardableResult
    private func act(_ message: Message, key: String, as act: Act = Act(), pipe: CallPipe? = nil) -> Bool {
        expireAnswer()
        var act = act
        act.started = runs.clock.now()
        return send(Call(message: message, key: key, purpose: .act(act), pipe: pipe))
    }
}

extension SpotRun {
    public func call(_ action: String, inputs: [TextBlock.Field] = []) async throws -> [TextBlock.Field] {
        try await frame(of: action, inputs: inputs)?.outputs ?? []
    }

    func frame(of action: String, inputs: [TextBlock.Field] = []) async throws -> Frame? {
        try await answer(to: Message(action, inputs: inputs), key: "call:\(action)", isPressed: false)
    }
}
