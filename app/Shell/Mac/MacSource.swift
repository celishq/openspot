import OpenspotCore

@MainActor
struct MacSource {
    let names: [String]
    let isRunning: () -> Bool
    let start: () -> Void
    let stop: () -> Void

    func follow(_ watch: MacWatch) {
        let isWanted = names.contains(where: watch.watches)
        if isWanted, !isRunning() { start() }
        if !isWanted, isRunning() { stop() }
    }
}
