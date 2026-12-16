import Foundation
import Observation

@MainActor
@Observable
public final class OwnChop {
    public private(set) var draft: Chop?
    @ObservationIgnored weak var book: SettingsBook?
    @ObservationIgnored private var lastWrite: Task<Void, Never>?
    @ObservationIgnored private(set) var edition = 0

    public func move(to chop: Chop) {
        if chop != draft { draft = chop }
    }

    public func settle() {
        guard let draft else { return }
        keep(draft)
        self.draft = nil
    }

    public func keep(_ chop: Chop) {
        guard let book, let author = book.author, author.chop != chop else { return }
        book.author = author.with(chop, isConfirmed: author.isConfirmed)
        write { try $0.keep(chop) }
    }

    public func place(_ file: URL, as layer: ChopLayer) {
        write { try $0.place(file, as: layer) }
    }

    public func remove(_ layer: ChopLayer) {
        write { try $0.remove(layer) }
    }

    func written() async {
        await lastWrite?.value
    }

    func isSettled(since read: Int) -> Bool {
        lastWrite == nil && edition == read
    }

    private func write(_ work: @escaping @Sendable (ChopFolder) throws -> Void) {
        guard let model = book?.model, let account = book?.author?.account else { return }
        let folder = model.files.chop(of: account)
        let earlier = lastWrite
        edition += 1
        let write = edition
        lastWrite = Task { [weak self] in
            await earlier?.value
            let done = await Task.detached(priority: .userInitiated) { () -> (chop: Chop, failure: String?) in
                do {
                    try work(folder)
                    return (folder.read(), nil)
                } catch {
                    return (folder.read(), (error as? SpotError)?.reason ?? error.localizedDescription)
                }
            }.value
            self?.take(done.chop, of: account, after: write)
            if let failure = done.failure { self?.book?.model?.toast(.failure(failure)) }
        }
    }

    private func take(_ chop: Chop, of account: String, after write: Int) {
        guard write == edition else { return }
        lastWrite = nil
        edition += 1
        guard let book, let author = book.author, author.account == account, author.chop != chop else { return }
        book.author = author.with(chop, isConfirmed: author.isConfirmed)
    }
}
