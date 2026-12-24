import Foundation

extension SettingRow {
    enum Group: Equatable {
        case own
        case place(SpotPlace)
        case alias
        case action
        case command
    }

    var group: Group {
        if key == ReservedSetting.alias { return .alias }
        if let place = SpotPlace(rawValue: key), place.hasTile { return .place(place) }
        guard kind == .key else { return .own }
        return isChangeable ? .action : .command
    }
}
