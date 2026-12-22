import Foundation

extension ThemeShelf {
    public func wear(picture: URL) async -> Bool {
        guard !isReading else { return true }
        guard await takeOwnTheme(), let next = skin, let place = surfaces?.pictures else { return false }
        isReading = true
        fault = nil
        defer { isReading = false }
        let isFirst = next.picture == nil
        async let read = isFirst ? Task.detached(operation: { SkinAtlas.readFacts(of: picture) }).value : nil
        let library = library
        let copy = await Task.detached { () -> URL? in
            guard SkinAtlas.readPhoto(picture, pixels: 64) != nil, let kept = try? library.add(picture, as: .pictures) else { return nil }
            return try? PictureLibrary.copy(kept, into: place)
        }.value
        let facts = await read
        guard let copy else { return refuse("Openspot cannot read the picture \(picture.lastPathComponent).") }
        guard var latest = skin, latest.isSame(as: next) else { return false }
        latest.wear(copy, guess: facts.map { SkinGuess(facts: $0, labels: [:]) })
        change(latest)
        await readList()
        if let facts { refine(copy, of: picture, facts: facts) }
        return true
    }

    public func trash(photo: URL) async {
        if isHeld, skin?.picture?.lastPathComponent == photo.lastPathComponent, let before = heldFrom { change(before) }
        await trash(photo) { $0.photos.removeAll { $0 == photo } }
    }

    func trash(_ file: URL, from list: (inout PictureLibrary.Shown) -> Void) async {
        var shown = self.list
        list(&shown)
        hold(shown)
        let (trash, library) = (trash, library)
        hold(await Task.detached {
            try? trash(file)
            return library.read()
        }.value)
    }

    func readList() async {
        let library = library
        hold(await Task.detached { library.read() }.value)
    }

    public func settle() async {
        await refining?.value
    }

    private func refine(_ worn: URL, of picture: URL, facts: SkinTexture.Facts) {
        let mark = edits
        refining = Task { [weak self, labels] in
            let words = await labels(picture)
            guard let self, edits == mark, var latest = skin, latest.picture == worn else { return }
            latest.refine(SkinGuess(facts: facts, labels: words))
            change(latest)
        }
    }

    public func takeOffPicture() {
        guard var next = skin, next.picture != nil else { return }
        next.wear(nil, guess: nil)
        change(next)
    }

    public func reset() async {
        guard let picture = skin?.picture else { return }
        async let read = Task.detached(operation: { SkinAtlas.readFacts(of: picture) }).value
        async let words = labels(picture)
        guard let facts = await read else { return }
        let guess = SkinGuess(facts: facts, labels: await words)
        guard var next = skin, next.picture == picture else { return }
        next.take(guess)
        change(next)
    }
}
