import Foundation

extension SpotRun {
    public func press(_ part: SpotPart, as press: Press = .stays) {
        let key = Self.key(part: part.id)
        if let running = running(key) {
            return pressAgain(running)
        }
        guard let generation = panel?.advance() else { return }
        editing = nil
        if let act = part.act, case .commands = act { return perform(act) }
        let handler = part.act?.word ?? part.id
        guard !press.closes else {
            return self.press(Message(handler, inputs: (panel?.inputs ?? []) + part.carried), key: key, showsAfter: false, as: press)
        }
        change(handler, to: nil, carrying: part.carried, key: key, generation: generation, keeping: nil, showsAfter: part.after == .stay)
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

    func cardPress(of id: String) -> @MainActor (Press) -> Void {
        let node = state.face.node(id)
        if let act = node?.part?.act, case .commands = act { return { [weak self] _ in self?.perform(act) } }
        let message = Message(node?.part?.act?.word ?? id, inputs: stackPageInputs + (node?.block.carried ?? []))
        return { [weak self] press in self?.act(message, key: Self.key(part: id), as: Act(press: press)) }
    }

    func pick(_ item: SpotItem, as press: Press = .stays) {
        if let act = item.act, case .commands = act { return perform(act) }
        self.press(picking(item), as: press)
    }

    public func pick(_ item: SpotItem, then answered: @escaping @MainActor (CallAnswer) -> Void) {
        if let act = item.act, case .commands = act {
            perform(act)
            return answered(.done)
        }
        press(picking(item), untilDone: item.after == .done, then: answered)
    }

    func perform(_ act: BlockAct) {
        act.perform(on: runs.api, by: spot) { [weak self] in self?.failure = $0 }
    }

    public func answer(toPick item: SpotItem) async -> CallAnswer {
        await answer(toPress: picking(item))
    }

    func picking(_ item: SpotItem) -> Message {
        guard item.isToggle else {
            let message = ScriptEntry.press.message([item.run], then: item.carried)
            return item.act?.word.map { Message($0, inputs: message.inputs) } ?? message
        }
        var message = Self.setting(item.switchID ?? item.run, to: item.isOn ? "false" : "true")
        message.inputs += item.carried
        return message
    }

    func acting(_ action: CommandAction, item: SpotItem?) -> Message {
        let inputs = item.map { [TextBlock.Field(key: Self.itemInput, value: $0.run)] + $0.carried } ?? []
        return Message(action.callName, inputs: inputs + action.carried)
    }

    public func answer(to action: CommandAction, item: SpotItem?, untilDone: Bool = false) async -> CallAnswer {
        await answer(toPress: acting(action, item: item), untilDone: untilDone || Press(action, on: item).closesWhenDone)
    }

    func answer(toPress message: Message, untilDone: Bool = false) async -> CallAnswer {
        await withCheckedContinuation { waiting in
            press(message, untilDone: untilDone) { waiting.resume(returning: $0) }
        }
    }

    func press(_ message: Message, untilDone: Bool = false, then answered: @escaping @MainActor (CallAnswer) -> Void) {
        let key = Self.key(of: message)
        if let running = running(key) {
            pressAgain(running)
            return answered(.stopped)
        }
        expireAnswer()
        send(message, key: key, untilDone: untilDone) { [weak self] first in
            if case .failure(let error) = first { self?.fail(error) }
            answered((try? first.get()) ?? .stopped)
        }
    }

    func set(_ item: SpotItem, to value: String, as press: Press = .stays) {
        self.press(Self.setting(item.run, to: value), as: press)
    }

    func run(_ action: CommandAction, item: SpotItem?, as press: Press = .stays, ended: (() -> Void)? = nil) {
        self.press(acting(action, item: item), as: press, ended: ended)
    }

    func pressAgain(_ call: ScriptCall) {
        guard scriptMode.keepsState else { return stopPressed(call) }
        guard runs.clock.now().timeIntervalSince(call.started) >= Self.pressPause else { return }
        let heard = call.heard
        call.halt()
        after(.seconds(runs.stopPause), key: "stop:\(call.key)") { [weak self] in
            guard let self, call.heard == heard, calls.contains(where: { $0 === call }) else { return }
            stop(call)
        }
    }

    func stopPressed(_ call: ScriptCall) {
        if runs.clock.now().timeIntervalSince(call.started) >= Self.pressPause { stop(call) }
    }

    func press(_ message: Message, key: String? = nil, showsAfter: Bool = true, as press: Press, ended: (() -> Void)? = nil, pipe: CallPipe? = nil) {
        let key = key ?? Self.key(of: message)
        if let running = running(key) {
            pressAgain(running)
            ended?()
            return
        }
        let isSent = act(message, key: key, as: Act(showsAfter: showsAfter, ended: { end in
            pipe?.ended?(end)
            ended?()
        }, press: press), pipe: pipe)
        if !isSent { ended?() }
    }
}
