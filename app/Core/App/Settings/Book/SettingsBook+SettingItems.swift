import Foundation

extension SettingsBook {
    func readSettingItems(of spot: String) {
        guard let run = model?.runsByID[spot] else { return }
        for setting in run.spot.settings where setting.parameter.type == ValueType.items {
            Task { [weak self] in await self?.readItems(of: setting.id, in: spot) }
        }
    }

    func readItems(of setting: String, in spot: String) async {
        guard let run = model?.runsByID[spot], let frame = try? await run.frame(of: setting) else { return }
        let key = SettingRow.item(setting, of: spot)
        let next = SettingItems(frame, of: run.spot)
        if settingItems[key] != next { settingItems[key] = next }
    }
}
