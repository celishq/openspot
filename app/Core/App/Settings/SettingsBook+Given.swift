import Foundation

extension SettingsBook {
    func readGiven(of spot: String) {
        guard let run = model?.runsByID[spot] else { return }
        for setting in run.spot.settings where setting.parameter.type == ValueType.items {
            let key = SettingRow.item(setting.id, of: spot)
            Task { [weak self] in
                guard let frame = await run.frame(of: setting.id), let self else { return }
                let next = SettingItems(frame, of: run.spot)
                if given[key] != next { given[key] = next }
            }
        }
    }
}
