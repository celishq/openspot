public struct FramedSticker: Identifiable, Equatable, Sendable {
    public let sticker: SkinSticker
    public let frame: LookFrame?

    public var id: String {
        frame.map { "\(sticker.id)\(LookTarget.frameMark)\($0.name)" } ?? sticker.id
    }
}
