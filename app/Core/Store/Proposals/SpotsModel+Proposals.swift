import Foundation

extension SpotsModel {
    func showStore(proposal event: String, title: String?, _ fetch: @escaping @Sendable () async throws -> StoreSource) async throws -> StoreSource? {
        let wasOpen = isHubOpen
        asOnePress {
            openHub(at: .store)
            hub.open(Proposal(event: event, title: title ?? "Release"))
        }
        guard hubStore != nil else { return nil }
        do {
            let source = try await fetch()
            guard hub.opening?.event == event, let store = hubStore else { return source }
            let isShown = await store.show(opened: source)
            guard hub.opening?.event == event else { return source }
            guard isShown, let id = store.page?.id else {
                hub.change(event, to: .failed("Openspot can't open this release."))
                return nil
            }
            hub.land(event, as: id)
            return openFresh(id, wasOpen: wasOpen) ? source : nil
        } catch {
            hub.change(event, to: .failed(SpotError.reason(of: error)))
            throw error
        }
    }

    public func approveProposal() {
        judgeProposal(.approved, reason: "")
    }

    public func rejectProposal(reason: String) {
        judgeProposal(.rejected, reason: reason)
    }

    private func judgeProposal(_ verdict: StoreVerdict, reason: String) {
        asOnePress {
            guard let proposal = hub.pageItem?.store?.proposal, proposal.state == .waiting else { return }
            hub.change(proposal.event, to: .judging(verdict))
            let (places, account) = (files, account)
            Task {
                switch await Store.run({ try await StoreModeration(in: places, by: account).judge(proposal.event, verdict, reason: reason) }) {
                case .success(let said):
                    hub.change(proposal.event, to: .judged(verdict))
                    toast(ToastNote(words: said.trimmingCharacters(in: .newlines)))
                case .failure(let error):
                    hub.change(proposal.event, to: .waiting)
                    toast(.failure(SpotError.reason(of: error)))
                }
            }
        }
    }
}
