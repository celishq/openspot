import Foundation

public enum AppSwitch: String, CaseIterable, Sendable {
    case slow, login, autoUpdate = "auto-update", link, agentSkill = "agent-skill"

    var act: String {
        switch self {
        case .slow: "changes how fast the panel moves"
        case .login, .link, .agentSkill: "changes your Mac"
        case .autoUpdate: "changes how Openspot updates"
        }
    }

    var used: String {
        switch self {
        case .slow: "changed slow motion"
        case .login: "changed whether Openspot opens at login"
        case .autoUpdate: "changed whether Openspot updates itself"
        case .link: "changed the openspot command in Terminal"
        case .agentSkill: "changed the Openspot skill of your agents"
        }
    }

    var needsApp: Bool {
        self == .slow || self == .autoUpdate
    }

    func isOn(mac: Mac, app: (any RunningApp)?) async -> Bool? {
        switch self {
        case .slow: await app?.slowMotion(nil) ?? nil
        case .login: mac.login()?.isOn()
        case .autoUpdate: await app?.update?.isAutomatic
        case .link: mac.link()?.isOn
        case .agentSkill: mac.skill()?.isLinked()
        }
    }

    func turn(_ isOn: Bool, mac: Mac, app: (any RunningApp)?) async throws {
        switch self {
        case .slow:
            _ = await app?.slowMotion(isOn)
        case .login:
            guard let login = mac.login() else { throw SpotError.failed(1, "This copy of Openspot cannot open at login. Move it to Applications, then try again.") }
            try login.set(isOn)
        case .autoUpdate:
            guard let update = await app?.update else { throw UpdateCall.unavailable }
            await update.setAutomatic(isOn)
        case .link:
            guard let link = mac.link() else { throw SpotError.failed(1, "This copy of Openspot cannot put openspot in Terminal.") }
            try link.set(isOn)
        case .agentSkill:
            guard let skill = mac.skill() else { throw SpotError.failed(1, "This copy of Openspot has no skill for your agents.") }
            try skill.set(isOn)
        }
    }
}
