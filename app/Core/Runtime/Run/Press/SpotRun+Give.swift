import Foundation

extension SpotRun {
    @discardableResult
    func drop(_ value: Thing, as name: String? = nil, closing press: Press = .stays) -> Bool {
        guard let offer = spot.dropActions(value).first(where: { name == nil || $0.name == name }) else { return false }
        waitingFiles.append((offer.message(for: value), offer.takesPipe ? pipe(for: offer, stream: value.stream) : nil, press))
        startWaitingFiles()
        return true
    }

    public func dragged(_ items: [SpotItem]) {
        guard !items.isEmpty else { return }
        waitingFiles.append((ScriptEntry.drag.message(items.map(\.run)), nil, .stays))
        startWaitingFiles()
    }

    func startWaitingFiles() {
        guard !waitingFiles.isEmpty, !calls.contains(where: { $0.kind == .work }) else { return }
        let (message, pipe, press) = waitingFiles.removeFirst()
        act(message, key: Self.cardKey, as: Act(ended: pipe?.ended, press: press), pipe: pipe)
    }

    func run(_ offer: TakingAction, with value: Thing, stream: (any ByteStream)? = nil, as press: Press = .stays) {
        guard offer.takesPipe else { return self.press(offer.message(for: value), as: press) }
        self.press(offer.message(for: value), as: press, pipe: pipe(for: offer, stream: stream ?? value.stream))
    }

    func take(subject value: Thing, of offer: TakingAction, stream: (any ByteStream)?) {
        take(subject: offer.message(for: value).inputs)
        guard offer.takesPipe else { return }
        subjectPipe = (offer.name, pipe(for: offer, stream: stream ?? value.stream))
    }

    func pipe(for offer: TakingAction, stream: any ByteStream) -> CallPipe {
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
}
