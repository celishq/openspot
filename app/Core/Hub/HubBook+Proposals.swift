import Foundation

extension HubBook {
    public var opening: Proposal? {
        proposals.last.flatMap { $0.isOpening ? $0 : nil }
    }

    func open(_ proposal: Proposal) {
        proposals = proposals.filter { $0.event != proposal.event } + [proposal]
    }

    func endOpening() {
        if proposals.contains(where: \.isOpening) { proposals.removeAll(where: \.isOpening) }
    }

    func endJudged() {
        let isLeft = { [picked = selection.picked] (proposal: Proposal) in proposal.isJudged && proposal.item != picked }
        if proposals.contains(where: isLeft) { proposals.removeAll(where: isLeft) }
    }

    func land(_ event: String, as item: String) {
        guard var proposal = proposals.first(where: { $0.event == event }) else { return }
        proposal.item = item
        proposal.state = .waiting
        proposals = [proposal]
        settle()
    }

    func forgetProposals() {
        guard !proposals.isEmpty else { return }
        proposals = []
        settle()
    }

    func change(_ event: String, to state: Proposal.State) {
        guard let index = proposals.firstIndex(where: { $0.event == event }) else { return }
        proposals[index].state = state
        settle()
    }
}
