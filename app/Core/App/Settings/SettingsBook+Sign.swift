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

    public func place(_ file: URL, asSign layer: ChopLayer) async {
        await changeSign { try $0.place(file, as: layer) }
    }

    public func remove(sign layer: ChopLayer) async {
        await changeSign { try $0.remove(layer) }
    }

    private func changeSign(_ work: @escaping @Sendable (ChopFolder) throws -> Void) async {
        guard let model, let account = author?.account else { return }
        let folder = model.files.chop(of: account)
        await signWrite?.value
        let changed = await Task.detached(priority: .userInitiated) { () -> (chop: Chop, failure: String?) in
            do {
                try work(folder)
                return (folder.read(), nil)
            } catch {
                return (folder.read(), (error as? SpotError)?.reason ?? error.localizedDescription)
            }
        }.value
        if let author, author.account == account, author.chop != changed.chop { self.author = author.with(changed.chop, isConfirmed: author.isConfirmed) }
        if let failure = changed.failure {
            model.toast(.failure(failure))
        } else {
            signEdition += 1
        }
    }
}
