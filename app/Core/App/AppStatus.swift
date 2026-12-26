import Foundation

struct AppStatus: PrintedRecord {
    let version: String
    let macos: String
    let model: String
    let panelKey: String
    let fixKey: String
    let slow: Bool?
    let login: Bool?
    let link: Bool?
    let agentAccess: Bool?
    let update: String?
    let calls: Int?
    let firstLaunch: Bool?

    private enum CodingKeys: String, CodingKey {
        case version, macos, model
        case panelKey = "panel-key"
        case fixKey = "fix-key"
        case agentAccess = "agent-access"
        case slow, login, link, update, calls, firstLaunch
    }

    var blocks: [[(String, String?)]] {
        [[
            ("item", "status"), ("version", version), ("macos", macos), ("model", model), (CodingKeys.panelKey.rawValue, panelKey), (CodingKeys.fixKey.rawValue, fixKey), ("slow", slow.map(String.init)), ("login", login.map(String.init)), ("link", link.map(String.init)), (CodingKeys.agentAccess.rawValue, agentAccess.map(String.init)),
            ("update", update), ("calls", calls.map(String.init)), ("firstLaunch", firstLaunch.map(String.init))
        ]]
    }
}
