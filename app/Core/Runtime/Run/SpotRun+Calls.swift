import Foundation

extension SpotRun {
    @discardableResult
    func send(_ call: Call) -> Bool {
        var call = call
        if case .ask = call.purpose {} else {
            if let action = try? spot.action(call.handler) {
                if let value = action.value, !call.message.inputs.contains(where: { $0.key == Self.valueInput }) {
                    call.message.inputs.append(.init(key: Self.valueInput, value: value))
                }
                do {
                    call.message.inputs = try action.check.checked(call.message.inputs, keepingUndeclared: true, takingUploads: spot.remoteSpot != nil)
                } catch SpotError.missing(_, let input, let article) where call.isPressed {
                    refuse(call, SpotError.fault("\(SpotError.missing(action.title ?? action.id, input: input, article: article).reason) To ask people for it, \(spot.name) prints a form when it's missing."))
                    return true
                } catch {
                    refuse(call, error)
                    return true
                }
            }
            acted()
        }
        return link.send(OpenCall(call, waits: spot.waits(on: call.handler), started: runs.clock.now()))
    }

    private func refuse(_ call: Call, _ error: Error) {
        switch call.purpose {
        case .form(let waiting):
            waiting.resume(throwing: error)
        case .act(let act):
            log(OpenCall(call, started: runs.clock.now()), .failed(error), errors: Data())
            act.first?.end(.stopped)
            fail(error)
            act.ended?(.failed(error))
        case .ask:
            break
        }
    }

    private func refusal(of lines: Frame, in call: OpenCall) -> SpotError? {
        if let failure = lines.failure { return failure }
        let outputs = lines.outputs
        guard lines.isOut, let action = try? spot.action(call.request.handler), let fault = action.fault(in: outputs) else { return nil }
        return .fault(fault)
    }

    static func shutPanel(_ view: String) -> SpotError {
        .fault("Its \(view) needs the panel, which this action closes. Add `close = false` to the action.")
    }

    func acted() {
        guard OwnedSheet.owner(of: spot.id) == nil else { return }
        runs.usage.acted(spot, at: runs.clock.now())
    }

    func answer(to message: Message, key: String, chain: [String] = [], isPressed: Bool = true, pipe: CallPipe? = nil) async throws -> Frame? {
        try await withCheckedThrowingContinuation { waiting in
            if !send(Call(message: message, key: key, purpose: .form(waiting), chain: chain, isPressed: isPressed, pipe: pipe)) { waiting.resume(returning: nil) }
        }
    }

    func take(_ text: String, _ lines: Frame, of call: OpenCall) async {
        if call.answered == nil { call.answered = Date().timeIntervalSince(call.begin) }
        if call.refusal == nil { call.refusal = refusal(of: lines, in: call) }
        if lines.isOut || lines.failure != nil { runs.answerPushed(lines, from: spot.id) }
        call.made.take(lines)
        if call.made.kind != .read, says(call.made), !acts.contains(where: { $0 === call.made }) { showActs() }
        switch call.request.purpose {
        case .ask(let ask):
            if lines.isPicture {
                await takeAnswer(lines, frame: text, to: ask, keeping: typedPart)
                call.hasAnswer = true
            } else {
                call.lastHead = lines
                takeEffects(frame: text)
            }
        case .act(let act):
            if act.press.closes, lines.isForm {
                call.refusal = Self.shutPanel("form")
                return
            }
            if call.marks.contains(.page) {
                act.first?.end(.moved)
            }
            if act.first == nil, call.request.isPressed, lines.isForm, let form = ItemForm(output: lines) {
                call.marks.formUnion([.picture, .form])
                return onReport(.pressForm(form, action: call.request.handler))
            }
            if act.first?.take(lines) == true {
                if lines.isForm {
                    call.marks.formUnion([.picture, .form])
                    return
                }
            }
            if lines.isPicture {
                if await takePicture(lines, frame: text, of: act) {
                    call.marks.insert(.picture)
                    drewFrame(call.made)
                }
            } else {
                if !scriptMode.keepsState, lines.root?.fields.first?.key == RootKey.frame.rawValue { takeState(lines) }
                takeEffects(frame: text)
            }
        case .form:
            if lines.isForm || !call.form.isForm { call.form = lines }
        }
    }

    func take(_ text: String, _ lines: Frame) async {
        if lines.isPicture {
            await takePicture(lines, frame: text, of: nil)
        } else {
            if lines.root?.fields.first?.key == RootKey.frame.rawValue { takeState(lines) }
            takeEffects(frame: text)
        }
    }

    func take(answers text: String?, to query: String, of call: OpenCall, _ end: ScriptCall.End, errors: Data) {
        takeAnswers(text.map { Frame(text: $0, of: spot).answers } ?? [], to: query, isStopped: Self.isStop(end))
        call.hasAnswer = text != nil
        finish(call, end, errors: errors)
    }

    func takeEnd(of call: OpenCall, _ end: ScriptCall.End) async {
        guard case .ended = end, !call.hasAnswer, case .ask(let ask) = call.request.purpose else { return }
        call.hasAnswer = true
        await takeAnswer((call.pushed ?? call.lastHead)?.withoutEffects() ?? .empty, frame: "", to: ask)
    }

    private static func isStop(_ end: ScriptCall.End) -> Bool {
        if case .stopped = end { return true }
        return false
    }

    func close(_ call: OpenCall, _ end: ScriptCall.End, errors: Data) async {
        await takeEnd(of: call, end)
        finish(call, end, errors: errors)
    }

    func finish(_ call: OpenCall, _ end: ScriptCall.End, errors: Data = Data()) {
        call.made.endAsk()
        var end = end
        switch end {
        case .ended: end = call.refusal.map { .failed($0) } ?? end
        case .failed(let error as SpotError): end = .failed(error.taking(call.refusal))
        default: break
        }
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

    func lose(_ call: OpenCall, _ end: ScriptCall.End, errors: Data = Data()) {
        log(call, end, errors: errors)
        switch call.request.purpose {
        case .ask(.answer(let query)):
            takeAnswers([], to: query, isStopped: true)
        case .ask:
            break
        case .act(let act):
            act.first?.end(.stopped)
            if let undo = act.undo { state = undo }
            callEnded(call.made)
            act.ended?(end)
        case .form(let waiting):
            callEnded(call.made)
            answer(waiting, of: call, end)
        }
    }

    private func log(_ call: OpenCall, _ end: ScriptCall.End, errors: Data) {
        guard isLogged else { return }
        let request = call.request
        let values = fieldValues
        var sent = message(of: request, values: values)
        sent.settings = []
        let isPrivate = spot.takesChannels
        let record = runs.record(spot, sent.handler, input: isPrivate ? nil : values.hiding(sent.text), frames: isPrivate ? [] : call.frames.map(values.hiding), errors: isPrivate ? Data() : values.hiding(errors), end: end, event: request.event, started: call.made.started, begin: call.begin, requestLine: call.requestLine)
        guard let record, case .failed(let error) = end else { return }
        let text = fieldValues.hiding(SpotError.line(of: error, by: spot.name))
        if text != failure { runs.keep(failure: text, record, of: spot) }
    }

    private func answer(_ waiting: CheckedContinuation<Frame?, Error>, of call: OpenCall, _ end: ScriptCall.End) {
        switch end {
        case .stopped: waiting.resume(returning: nil)
        case .ended: waiting.resume(returning: call.form.selecting(call.selected))
        case .failed(let error): waiting.resume(throwing: fieldValues.hiding(error))
        }
    }

    private func ended(_ call: OpenCall, _ end: ScriptCall.End) {
        if case .ended = end, !call.marks.contains(.form), !call.form.isForm { dropPicked(by: call.request.message) }
        let purpose = call.request.purpose
        if case .form(let waiting) = purpose {
            callEnded(call.made)
            return answer(waiting, of: call, end)
        }
        if case .act(let act) = purpose {
            if case .stopped = end { act.first?.end(.stopped) } else { act.first?.end(call.marks.contains(.page) ? .moved : .done) }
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
                if let event, spot.triggers.reachesHidden(event.name) { show(need: .clock, event: event) }
            }
        case (.ask(let ask), .failed(let error)):
            take(error, of: ask)
        case (.act(let act), .stopped):
            if let undo = act.undo { state = undo }
        case (.act(let act), .ended):
            expireAnswer()
            if let selected = call.selected, spot.hasSheet {
                show(selecting: selected, need: .change)
            } else if !call.marks.contains(.picture), act.showsAfter {
                showOnce()
            }
        case (.act(let act), .failed(let error)):
            expireAnswer()
            if let undo = act.undo { state = undo }
            let item = Self.item(of: call.request.message)
            fail(error, tells: act.tells, item: item)
            if act.tells, runs.isPanelOpen, let started = act.started, runs.clock.now().timeIntervalSince(started) < MotionTokens.refusalWindow { onReport(.refused(item)) }
            if act.showsAfter { showOnce() }
        default:
            break
        }
        callEnded(call.made)
        if case .act(let act) = purpose { act.ended?(end) }
        showAgainIfAsked()
    }

    static func item(of message: Message) -> String? {
        message.handler == ScriptEntry.press.name ? message.inputs.first { $0.key == itemInput }?.value : nil
    }
}
