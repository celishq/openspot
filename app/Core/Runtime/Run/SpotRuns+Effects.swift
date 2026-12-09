import Foundation

extension SpotRuns {
    func take(_ effect: SpotEffect, from callLink: CallLink?) -> Bool {
        guard let callLink else { return takeFromPerson(effect) }
        take(effect, of: callLink.spot.id, call: callLink.call)
        return true
    }

    func take(_ effect: SpotEffect, of spot: String, call: Call?) {
        guard let run = byID[spot] else { return }
        if let call, run.isOutOfDate(call) { return }
        run.take(effect, of: call)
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
