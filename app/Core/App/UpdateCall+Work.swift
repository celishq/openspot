import Foundation

extension UpdateCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let app = context.app else { return CommandAnswer.notRunning(self == .check ? "update check" : "update install") }
        return switch self {
        case .check:
            CommandAnswer.work {
                guard await app.checkUpdate() else { throw SpotError.failed(1, "This copy of Openspot does not update itself.") }
                return ""
            }
        case .install:
            CommandAnswer.work {
                guard try await app.installUpdate() else { throw SpotError.failed(1, "No update is ready. Run `openspot update check` first.") }
                return ""
            }
        }
    }
}
