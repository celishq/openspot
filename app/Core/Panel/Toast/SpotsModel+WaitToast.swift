import Foundation

extension SpotsModel {
    static let waitToastPause: Duration = .seconds(3)

    func startWait(_ words: String?, of spot: String?) -> @MainActor () -> Void {
        guard let words, let spot else { return {} }
        let id = "wait:\(UUID().uuidString)"
        let wait = Task { [weak self, clock = runs.clock] in
            do { try await clock.sleep(Self.waitToastPause, Self.waitToastPause / 10) } catch { return }
            guard !Task.isCancelled else { return }
            self?.toast(.work("\(words)…", id: id), of: spot)
        }
        return { [weak self] in
            wait.cancel()
            self?.toasts.drop(id, of: spot)
        }
    }
}
