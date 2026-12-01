import Foundation

struct MenuBarCalls {
    let places: AppPlaces
    let app: (any RunningApp)?

    func show(_ id: String, _ isShown: Bool) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            if isShown, try places.spots.scan().scripts.first(where: { $0.id == id })?.offers(.menuBar) == false {
                throw SpotError.failed(1, "\(id) does not name \"menubar\" in its places, so it cannot show in the menu bar.")
            }
            let config = try places.config.change { $0.arrangement.set(isInMenuBar: isShown, of: id) }
            await app?.configChanged(.spots([id]), to: config)
            return ""
        }
    }
}
