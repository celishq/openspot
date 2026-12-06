import Foundation

extension SpotsModel {
    public func run(_ fix: Fix) {
        asOnePress {
            switch fix {
            case .url(let url):
                if let access = MacAccess(pane: url), openSettings(at: .accessOf(access)) { return }
                host.open(url)
            case .settings(let place): _ = openSettings(at: place)
            case .schedule(let id): runs.allowSchedule(of: id)
            case .unhide(let row): changeSearch(.unhide(spot: row.spot, run: row.run))
            case .failures(let id): showTimeline(about: id, tag: Timeline.failureTag)
            case .undo: break
            }
        }
    }
}
