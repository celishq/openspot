import Foundation

extension SettingRow {
    enum Group: Equatable {
        case use
        case own
        case reach
        case place(SpotPlace)
        case alias
        case action
        case command
    }

    var group: Group {
        if key == ReservedSetting.enabled { return .use }
        if writes == true { return .reach }
        if key == ReservedSetting.alias { return .alias }
        if let place = SpotPlace(key: key), place.hasTile { return .place(place) }
        guard kind == .key else { return .own }
        return isChangeable ? .action : .command
    }

    public var shortcutTitle: String {
        if opens(.open) { return "Open \(name)" }
        return group == .place(.float) ? SpotPlace.float.name : title
    }
}
