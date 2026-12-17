import Foundation

public struct SkinGuess: Equatable, Sendable {
    public let material: Skin.Material
    public let lay: Skin.Lay
    public let shape: Double
    public let touch: Double

    private static let softWords: Set<String> = ["cord", "yarn", "textile", "grass", "moss", "rug", "feather", "wool", "carpet", "fabric"]
    private static let hardWords: Set<String> = ["rocks", "brick", "wood_natural", "wood_processed", "concrete", "cliff", "stone", "tile", "pavement", "mineral", "marble", "granite"]
    private static let wetWords: Set<String> = ["liquid", "water", "underwater", "water_body", "ocean"]
    private static let vague: Set<String> = [
        "material", "structure", "art", "illustrations", "painting", "outdoor", "land", "people", "adult", "animal", "mammal", "pattern"
    ]

    public init(facts: SkinTexture.Facts, labels: [String: Double]) {
        let sum = { (words: Set<String>) in words.reduce(0) { $0 + (labels[$1] ?? 0) } }
        let top = { (words: Set<String>) in words.map { labels[$0] ?? 0 }.max() ?? 0 }
        let soft = sum(Self.softWords), hard = sum(Self.hardWords), wet = top(Self.wetWords)
        let known = Self.softWords.union(Self.hardWords).union(Self.wetWords).union(Self.vague)
        let other = labels.filter { !known.contains($0.key) }.values.max() ?? 0
        let sky = max(labels["sky"] ?? 0, labels["outdoor"] ?? 0)
        let isCloud = max(labels["cloudy"] ?? 0, labels["haze"] ?? 0) > 0.3 && top(["land", "water", "rocks"]) < 0.2 && facts.spread < 1.2

        material = if isCloud {
            .soft
        } else if max(soft, hard) > 0.5, sky < 0.2 {
            soft > hard ? .soft : .hard
        } else if facts.spread > 0.75 || facts.tone > 0.12 || sky > 0.4 {
            .flat
        } else if wet > 0.3, wet >= max(soft, hard), wet >= other {
            .liquid
        } else if other > 0.3, other > max(soft, hard) {
            .flat
        } else if max(soft, hard) > 0.06 {
            soft > hard ? .soft : .hard
        } else {
            .flat
        }
        lay = material == .flat ? .panel : .pieces
        shape = isCloud ? 0 : min(max(0.5 + (facts.coherence - 0.46) / 0.18 * 0.5, 0.42), 1)
        touch = isCloud ? 0.85 : shape < 0.7 ? 0.2 : 0.08
    }
}
