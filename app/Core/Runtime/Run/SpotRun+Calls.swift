import Foundation

extension SpotRun {
    @discardableResult
    func send(_ call: Request) -> Bool {
        var call = call
        if call.isAct {
            if let action = try? spot.action(call.handler) {
                do {
                    call.message.inputs = try action.check.checked(call.message.inputs, keepingUndeclared: true)
                } catch {
                    refuse(call, error)
                    return true
                }
            }
            if call.isPressed, call.chain.isEmpty, !call.isPreviewed, let action = try? spot.action(call.handler), action.dryRun {
                preview(call, title: action.title ?? action.id)
                return true
            }
            acted()
        }
        let opened = open(call, limit: limit(of: call))
        guard link.send(opened) else {
            opened.close(in: runs.callers)
            return false
        }
        return true
    }

    func open(_ request: Request, limit: TimeInterval?) -> Call {
        let id = UUID()
        let caller = runs.callers.issue(for: spot, call: id, reason: request.event?.name, request: SpotCaller.Request(request), keepsFix: true)
        let call = Call(request, id: id, caller: caller, started: runs.clock.now())
        call.arm(limit, clock: runs.clock)
        return call
    }

    private func limit(of request: Request) -> TimeInterval? {
        guard scriptMode.keepsState else { return request.limit ?? runs.limit(of: request.handler, given: nil) }
        switch request.purpose {
        case .ask: return runs.showLimit
        case .act: return runs.runLimit
        case .form: return request.chain.isEmpty ? runs.showLimit : nil
        case .reply: return request.limit ?? runs.showLimit
        }
    }

    private func preview(_ call: Request, title: String) {
        switch call.purpose {
        case .act(let act): act.first?.end(.stopped)
        case .form(let waiting): waiting.resume(returning: nil)
        case .ask, .reply: break
        }
        dryRun = DryRun(title: title, message: call.message, key: call.key)
        answered = nil
        var message = call.message
        message.inputs.append(Message.dryRun)
        var read = Request(message: message, key: Self.dryRunKey, limit: runs.showLimit, event: .sheet, purpose: .ask(.show(generation: partsGeneration, reports: true, query: "")))
        read.isPreviewed = true
        send(read)
        onReport(.dryRun)
    }

    public func runDryRun() {
        guard let previewed = dryRun else { return }
        dryRun = nil
        answered = nil
        var call = Request(message: previewed.message, key: previewed.key, purpose: .act(Act(started: runs.clock.now())))
        call.isPreviewed = true
        send(call)
    }

    private func refuse(_ call: Request, _ error: Error) {
        switch call.purpose {
        case .form(let waiting):
            waiting.resume(throwing: error)
        case .act(let act):
            act.first?.end(.stopped)
            fail(error)
            act.ended?(.failed(error))
        case .reply(let reply):
            reply.end(.failed(error))
        case .ask:
            break
        }
    }

    private func refusal(of lines: Frame, in call: Call) -> SpotError? {
        if let message = lines.root?.value(RootKey.error) { return .failed(1, message, fix: lines.root?.value(RootKey.help).flatMap(URL.init(string:))) }
        let outputs = lines.outputs
        guard lines.isOut, let action = try? spot.action(call.request.handler), let fault = action.fault(in: outputs) else { return nil }
        return .fault(fault)
    }

    func acted() {
        guard OwnedSheet.owner(of: spot.id) == nil else { return }
        runs.usage.acted(spot, at: runs.clock.now())
    }

    func answer(to message: Message, key: String, chain: [String] = [], isPressed: Bool = true) async throws -> Frame? {
        try await withCheckedThrowingContinuation { waiting in
            if !send(Request(message: message, key: key, purpose: .form(waiting), chain: chain, isPressed: isPressed)) { waiting.resume(returning: nil) }
        }
    }

    func take(_ text: String, _ lines: Frame, of call: Call) async {
        if case .reply(let reply) = call.request.purpose {
            reply.take(text)
            if reply.isFirst, lines.ends.isEmpty, !scriptMode.keepsState { stop(call.made) }
            return
        }
        if call.answered == nil { call.answered = Date().timeIntervalSince(call.begin) }
        if call.refusal == nil { call.refusal = refusal(of: lines, in: call) }
        if lines.isOut || lines.root?.value(RootKey.error) != nil { runs.answerPushed(lines, from: spot.id) }
        call.made.take(lines)
        if call.made.isAct, says(call.made), !acts.contains(where: { $0 === call.made }) { showActs() }
        switch call.request.purpose {
        case .ask(let ask):
            if lines.isPicture {
                await takeAnswer(lines, frame: text, to: ask, keeping: call.hasAnswer ? typedPart : nil)
                call.hasAnswer = true
            } else {
                call.lastHead = lines
                takeEffects(frame: text)
            }
        case .act(let act):
            if call.marks.contains(.page) {
                act.first?.end(.moved)
                showHeld()
            }
            if act.first?.take(lines) == true {
                if lines.isForm {
                    call.marks.insert(.picture)
                    showHeld()
                    return
                }
                if act.closes, !lines.isPicture, scriptMode.keepsState {
                    call.marks.insert(.closed)
                    onReport(.done)
                }
            }
            if lines.isPicture {
                if await takePicture(lines, frame: text, of: act) {
                    call.marks.insert(.picture)
                    drewFrame(call.made)
                }
            } else {
                takeEffects(frame: text)
            }
        case .form:
            if lines.isForm || !call.form.isForm { call.form = lines }
        case .reply:
            break
        }
    }

    func take(_ text: String, _ lines: Frame) async {
        if lines.isPicture {
            await takePicture(lines, frame: text, of: nil)
        } else {
            takeEffects(frame: text)
        }
    }

    func take(answers text: String?, to query: String, of call: Call, _ end: ScriptCall.End, errors: String) {
        takeAnswers(text.map { Frame(text: $0).answers } ?? [], to: query, isStopped: Self.isStop(end))
        call.hasAnswer = text != nil
        finish(call, end, errors: errors)
    }

    func takeEnd(of call: Call, _ end: ScriptCall.End) async {
        guard case .ended = end, !call.hasAnswer, case .ask(let ask) = call.request.purpose else { return }
        call.hasAnswer = true
        await takeAnswer((call.pushed ?? call.lastHead)?.withoutEffects() ?? .empty, frame: "", to: ask)
    }

    private static func isStop(_ end: ScriptCall.End) -> Bool {
        if case .stopped = end { return true }
        return false
    }

    func finish(_ call: Call, _ end: ScriptCall.End, errors: String = "") {
        guard !call.isClosed else { return }
        if case .reply(let reply) = call.request.purpose {
            close(call)
            return reply.end(end)
        }
        if call.isAsk { drop(call) }
        var end = end
        if case .ended = end, let refusal = call.refusal { end = .failed(refusal) }
        let silent = Self.silentFailure(of: call, end, errors: errors)
        let failed = silent.map { ScriptCall.End.failed($0) } ?? end
        if OwnedSheet.owner(of: spot.id) == nil {
            runs.usage.called(spot, call.outcome(failed), at: runs.clock.now())
        }
        log(call, failed, errors: errors)
        ended(call, end)
        if let silent { fail(silent, tells: false) }
        runs.settlePushed(of: spot.id)
    }

    func lose(_ call: Call, _ end: ScriptCall.End, errors: String = "") {
        guard !call.isClosed else { return }
        log(call, end, errors: errors)
        switch call.request.purpose {
        case .ask(.answer(let query)):
            close(call)
            takeAnswers([], to: query, isStopped: true)
        case .ask:
            close(call)
        case .act(let act):
            act.first?.end(.stopped)
            if let undo = act.undo { state = undo }
            close(call)
        case .form(let waiting):
            close(call)
            answer(waiting, of: call, end)
        case .reply(let reply):
            close(call)
            reply.end(end)
        }
    }

    private func log(_ call: Call, _ end: ScriptCall.End, errors: String) {
        guard isLogged else { return }
        let request = call.request
        let values = fieldValues
        var sent = message(of: request, values: values)
        sent.settings = []
        let record = runs.record(spot, sent.handler, input: values.hiding(sent.text), frames: call.frames.map(values.hiding), errors: values.hiding(errors), end: end, event: request.event, started: call.made.started, begin: call.begin)
        guard let record, case .failed(let error) = end else { return }
        let text = fieldValues.hiding(SpotError.line(of: error, by: spot.name))
        if text != failure { runs.keep(failure: text, record, of: spot) }
    }

    private func answer(_ waiting: CheckedContinuation<Frame?, Error>, of call: Call, _ end: ScriptCall.End) {
        switch end {
        case .stopped: waiting.resume(returning: nil)
        case .ended: waiting.resume(returning: call.form.selecting(call.selected))
        case .failed(let error): waiting.resume(throwing: fieldValues.hiding(error))
        }
    }

    private func ended(_ call: Call, _ end: ScriptCall.End) {
        let purpose = call.request.purpose
        if case .form(let waiting) = purpose {
            close(call)
            return answer(waiting, of: call, end)
        }
        if case .act(let act) = purpose {
            if case .stopped = end { act.first?.end(.stopped) } else { act.first?.end(.done) }
        }
        let isAnswer = if case .ask(let ask) = purpose { ask.isAnswer } else { false }
        if case .ended = end, failure != nil, !isAnswer, failedItem == nil || Self.item(of: call.request.message) == failedItem {
            failure = nil
            failedItem = nil
        }
        switch (purpose, end) {
        case (.ask(.show), .stopped):
            typed = nil
            list.stopLoading()
            if !call.hasAnswer {
                let event = eventAgain
                waiter = nil
                showsAgain = false
                sheetAgain = false
                eventAgain = nil
                if let event, spot.hearsEventsHidden { show(need: .clock, event: event) }
            }
        case (.ask(let ask), .failed(let error)):
            take(error, of: ask)
        case (.act(let act), .stopped):
            if let undo = act.undo { state = undo }
            showHeld()
        case (.act(let act), .ended):
            answered = nil
            if act.closes, !call.keepsPanel {
                onReport(.done)
            } else if !call.marks.contains(.closed) {
                showHeld()
            }
            if let selected = call.selected, spot.hasSheet {
                show(selecting: selected, need: .change)
            } else if !call.marks.contains(.picture), act.showsAfter {
                showOnce()
            }
        case (.act(let act), .failed(let error)):
            answered = nil
            if let undo = act.undo { state = undo }
            showHeld()
            let item = Self.item(of: call.request.message)
            fail(error, tells: act.tells, item: item)
            if act.tells, runs.isPanelOpen, let started = act.started, runs.clock.now().timeIntervalSince(started) < MotionTokens.refusalWindow { onReport(.refused(item)) }
            if act.showsAfter { showOnce() }
        default:
            break
        }
        close(call)
        if case .act(let act) = purpose { act.ended?(end) }
        showAgainIfAsked()
    }

    static func item(of message: Message) -> String? {
        message.handler == ScriptEntry.press.name ? message.inputs.first { $0.key == itemInput }?.value : nil
    }
}
