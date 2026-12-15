import Foundation

extension UpdateCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let app = context.app else { return CommandAnswer.notRunning(self == .check ? "update check" : "update install") }
        return CommandAnswer.work {
            guard let update = await app.update else { throw Self.unavailable }
            switch self {
            case .check: await update.check()
            case .install: try await update.install()
            }
            return ""
        }
    }

    static let unavailable = SpotError.failed(1, "This copy of Openspot does not update itself.")
}
