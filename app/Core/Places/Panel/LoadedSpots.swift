import Foundation

struct LoadedSpots {
    fileprivate struct Stamp: Equatable {
        let files: [String: FileStamp]
        let hosted: [Spot]
        let allowed: [SpotLock.Entry]
    }

    struct Scan {
        fileprivate let stamp: Stamp
        let result: ScanResult
        let live: ScanResult
        let stamps: [String: FileStamp]
        let unreviewed: Set<String>

        var off: Set<String> {
            Set(result.spots.filter(\.isOff).map(\.id))
        }
    }

    struct Change {
        let isOnlyNamed: Bool
        let isInstalledSetChanged: Bool
    }

    private var load = SpotLoad.empty
    private var allowed: [SpotLock.Entry] = []
    private var stamp: Stamp?
    private(set) var result = ScanResult(files: [], refused: [])
    private(set) var stamps: [String: FileStamp] = [:]
    private(set) var spots: [Spot] = []

    mutating func take(_ load: SpotLoad, allowed: [SpotLock.Entry]) {
        self.load = load
        self.allowed = allowed
    }

    func isCurrent(hosted: [Spot]) -> Bool {
        stamp == Stamp(files: load.stamp, hosted: hosted, allowed: allowed)
    }

    func scan(hosted: [Spot], in files: AppPlaces, config: Config, defaults: SpotChoices) -> Scan {
        let folder = files.spots
        var result = ((try? load.result(hosted: hosted)) ?? ScanResult(files: [SpotFile(id: "openspot", spots: hosted)], refused: [])).allowing(allowed)
        let faults = load.faultSpots(of: result)
        if !faults.isEmpty { result.files.append(SpotFile(id: FaultSpot.fileID, spots: faults)) }
        result.addSettings(in: files.config, read: config, defaults: defaults)
        var stamps: [String: FileStamp] = [:]
        for script in result.scripts where script.host == nil { stamps[script.id] = load.stamp(of: script) }
        let unreviewed = result.spots.filter { spot in
            spot.triggers.runsAlone && spot.host == nil && !spot.isBuiltIn && !folder.isCore(spot) && !allowed.contains { $0.holds(spot.id) }
        }
        return Scan(stamp: Stamp(files: load.stamp, hosted: hosted, allowed: allowed), result: result, live: result.live, stamps: stamps, unreviewed: Set(unreviewed.map(\.id)))
    }

    mutating func take(_ scan: Scan, patching ids: Set<String>?) -> Change {
        let next = scan.live.spots
        let change = Change(
            isOnlyNamed: ids.map { ids in scan.stamps.filter { !ids.contains($0.key) } == stamps.filter { !ids.contains($0.key) } } ?? false,
            isInstalledSetChanged: Set(next.map(\.url)) != Set(spots.map(\.url)) || scan.stamps != stamps
        )
        stamp = scan.stamp
        result = scan.result
        stamps = scan.stamps
        spots = next
        return change
    }
}
