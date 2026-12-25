import Foundation

enum CacheCall: NounCall {
    case get(String)
    case age(String)
    case set(String)

    static let noun = CommandNoun("cache", verbs: [
        CommandVerb(
            "get", "<name>",
            rule: CallRule(flags: .needsApp)
        ) { $0.one.map(Self.get) },
        CommandVerb("age", "<name>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.age) },
        CommandVerb(
            "set", "<name>",
            rule: CallRule(flags: [.needsApp, .readsInput])
        ) { $0.one.map(Self.set) },
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let spot = context.caller, let runs = context.runs else {
            return { CommandAnswer(errors: "`openspot cache` runs only in a run of a spot.\n", code: 2) }
        }
        let env = SpotEnv(spot: spot, cache: runs.cache, runs: runs, clock: runs.clock)
        switch self {
        case .get(let name):
            guard SpotCache.isName(name) else { return Self.fault(.badName(name), of: spot) }
            return { CommandAnswer(output: env.read(name)?.value ?? "") }
        case .age(let name):
            guard SpotCache.isName(name) else { return Self.fault(.badName(name), of: spot) }
            return { CommandAnswer(output: env.read(name).map { "\($0.age)\n" } ?? "") }
        case .set(let name):
            return {
                let value = await context.stdin.text()
                do throws(SpotCache.Failure) {
                    try env.keep(value, as: name)
                } catch {
                    return Self.answer(error, of: spot)
                }
                return CommandAnswer()
            }
        }
    }

    private static func fault(_ failure: SpotCache.Failure, of spot: Spot) -> CommandAPI.Work {
        { answer(failure, of: spot) }
    }

    private static func answer(_ failure: SpotCache.Failure, of spot: Spot) -> CommandAnswer {
        CommandAnswer(errors: failure.words(for: spot.name) + "\n", code: failure.code)
    }
}
