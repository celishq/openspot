extension Skin {
    public func on(_ card: SpotSize?) -> Skin {
        on(card.map(LookFrame.card))
    }

    public func on(_ frame: LookFrame?) -> Skin {
        guard let frame, stickers.contains(where: { !$0.fits.isEmpty }) else { return self }
        var next = self
        next.stickers = stickers.map { $0.on(frame) }
        return next
    }

    public func framed(on frames: [LookFrame]) -> [FramedSticker] {
        guard !frames.isEmpty else { return stickers.filter { !$0.hidden }.map { FramedSticker(sticker: $0, frame: nil) } }
        return stickers.flatMap { sticker in
            frames.map { sticker.on($0) }.enumerated().compactMap { index, placed in
                placed.hidden ? nil : FramedSticker(sticker: placed, frame: frames[index])
            }
        }
    }

    public mutating func remove(sticker id: String, on frame: LookFrame?, of frames: [LookFrame]) {
        guard let frame, let index = stickers.firstIndex(where: { $0.id == id }) else { return remove(sticker: id) }
        stickers[index] = stickers[index].fitting(stickers[index].on(frame), on: frame)
        stickers[index].fits[frame.name]?.hidden = true
        if frames.allSatisfy({ stickers[index].on($0).hidden }) { remove(sticker: id) }
    }

    public mutating func fit(_ placed: SkinSticker, on card: SpotSize?) {
        fit(placed, on: card.map(LookFrame.card))
    }

    public mutating func fit(_ placed: SkinSticker, on frame: LookFrame?) {
        guard let frame, let index = stickers.firstIndex(where: { $0.id == placed.id }) else { return put(placed) }
        stickers[index] = stickers[index].fitting(placed, on: frame)
    }
}
