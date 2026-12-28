public struct Chime: Equatable, Sendable {
    public let sound: Sound
    public let repeats: Bool

    public init(sound: Sound, repeats: Bool = false) {
        self.sound = sound
        self.repeats = repeats
    }
}

extension Config {
    func chime(for ask: SoundAsk, of spot: String) -> Chime? {
        let own = setting(SoundSetting.sound.rawValue, of: spot).flatMap(Sound.init(text:))
        let asked = if case .certain(let asked) = ask { asked } else { sound }
        let chosen = own ?? (sound == .silence ? .silence : asked)
        guard chosen != .silence else { return nil }
        let length = setting(SoundSetting.length.rawValue, of: spot).flatMap(SoundLength.init(rawValue:)) ?? soundLength
        return Chime(sound: chosen, repeats: length == .untilClicked)
    }
}
