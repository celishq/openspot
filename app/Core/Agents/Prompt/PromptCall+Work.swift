import Foundation

extension PromptCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let places = context.places
        return switch self {
        case .new(let words):
            CommandAnswer.work {
                guard !words.isEmpty else { throw SpotError.failed(1, SpotPrompt.wordsNeeded) }
                return SpotPrompt(places: places).building(words)
            }
        case .change(let id, let words, let failure):
            CommandAnswer.work { [runs = context.runs] in
                let folder = places.spots
                guard !folder.runsFromCore(id: id) else { throw SpotError.failed(1, SpotsFolder.uneditable(id)) }
                let load = KeptScan.shared.load(folder)
                let scan = try load.result()
                guard let spot = (scan.scripts + load.faultSpots(of: scan)).first(where: { $0.id == id }), !spot.isBuiltIn else {
                    throw SpotError.failed(1, "Openspot cannot find \(id). Check its ID with `openspot spot list`.")
                }
                return await SpotPrompt(places: places).readChange(of: spot.url, id: id, wish: words.isEmpty ? nil : words, failure: spot.fault == nil ? failure : nil, faults: spot.fault?.faults ?? [], runs: runs, stats: places.stats)
            }
        case .theme(let name, let words):
            CommandAnswer.work { [mac = context.mac] in
                guard !words.isEmpty else { throw SpotError.failed(1, ThemePrompt.wordsNeeded) }
                let themes = ThemeFolder(config: places.config, builtIn: mac.theme)
                let found = try themes.find(name)
                return ThemePrompt(theme: found.name, folder: themes.url, isBuiltIn: found.isBuiltIn, base: mac.theme, app: SpotPrompt.command()).asking(words)
            }
        }
    }
}
