extension Skin {
    public func on(_ card: SpotSize?) -> Skin {
        guard let card, stickers.contains(where: { !$0.fits.isEmpty }) else { return self }
        var next = self
        next.stickers = stickers.map { $0.on(card) }
        return next
    }

    public mutating func fit(_ placed: SkinSticker, on card: SpotSize?) {
        guard let card, let index = stickers.firstIndex(where: { $0.id == placed.id }) else { return put(placed) }
        stickers[index] = stickers[index].fitting(placed, on: card)
    }
}
