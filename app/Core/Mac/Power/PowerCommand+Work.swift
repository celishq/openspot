import Foundation

extension PowerCommand {
    func work(in context: CallContext) -> CommandAPI.Work? {
        return switch self {
        case .lidClosed: lidClosed(context)
        case .readings(let form): readings(form, context)
        }
    }

    private func lidClosed(_ context: CallContext) -> CommandAPI.Work {
        CommandAnswer.work { [mac = context.mac.power, output = context.output] in
            try await Mac.part(mac, "power helper").holdLidClosed {
                output.print("on\n")
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(86_400))
                }
            }
            return ""
        }
    }

    private func readings(_ form: PrintForm, _ context: CallContext) -> CommandAPI.Work {
        CommandAnswer.work { [mac = context.mac.power] in
            try form.text(of: try PowerReadings(sample: try await Mac.part(mac, "power helper").sample()))
        }
    }
}
