public struct Chime: Equatable, Sendable {
    public enum Repeat: String, CaseIterable, Sendable {
        case once = "Once"
        case untilClicked = "Until Clicked"
    }

    public internal(set) var sound = Sound.standard
    public internal(set) var repeats = Repeat.once

    public init(sound: Sound = .standard, repeats: Repeat = .once) {
        self.sound = sound
        self.repeats = repeats
    }
}

extension Config {
    func chime(for ask: SoundAsk, of spot: String) -> Chime? {
        let own = setting(AppSetting.sound.rawValue, of: spot).flatMap(Sound.init(text:))
        let asked = if case .certain(let asked) = ask { asked } else { chime.sound }
        let sound = own ?? (chime.sound == .silence ? .silence : asked)
        guard sound != .silence else { return nil }
        return Chime(sound: sound, repeats: setting(AppSetting.soundRepeat.rawValue, of: spot).flatMap(Chime.Repeat.init(rawValue:)) ?? chime.repeats)
    }
}
