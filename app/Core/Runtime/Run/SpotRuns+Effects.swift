import Foundation

extension SpotRuns {
    func take(_ effect: SpotEffect, from caller: SpotCaller?) -> Bool {
        guard let caller else { return takeFromPerson(effect) }
        take(effect, of: caller.spot.id, call: caller.call)
        return true
    }

    func take(_ effect: SpotEffect, of spot: String, call id: UUID?) {
        guard let run = byID[spot] else { return }
        let call = id.flatMap { id in run.opened.first { $0.id == id } }
        if let call, run.isOutOfDate(call) { return }
        run.take(effect, of: call)
    }

    func markPage(of caller: SpotCaller?) {
        guard let caller, let id = caller.call, let call = byID[caller.spot.id]?.opened.first(where: { $0.id == id }) else { return }
        call.marks.insert(.page)
    }

    private func takeFromPerson(_ effect: SpotEffect) -> Bool {
        let open = openID.flatMap { byID[$0] }
        switch effect {
        case .toast(let note):
            onReport("", .toast(note))
        case .dropToast(let id):
            onReport("", .dropToast(id))
        case .select(let item):
            guard let open else { return false }
            open.show(selecting: item, need: .change)
        case .route(let move):
            guard let open else { return false }
            onReport(open.spot.id, .move(move))
        case .attachment:
            return false
        }
        return true
    }
}
