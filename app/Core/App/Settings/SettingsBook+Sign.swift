import Foundation

extension SettingsBook {
    public func keep(sign chop: Chop) {
        guard let model, let author, author.chop != chop else { return }
        self.author = author.with(chop, isConfirmed: author.isConfirmed)
        let folder = model.files.chop(of: author.account)
        let earlier = signWrite
        signWrite = Task { [weak self] in
            await earlier?.value
            let failure = await Task.detached(priority: .userInitiated) { () -> String? in
                do {
                    try folder.keep(chop)
                    return nil
                } catch {
                    return (error as? SpotError)?.reason ?? error.localizedDescription
                }
            }.value
            if let failure { self?.model?.toast(.failure(failure)) }
        }
    }
}
