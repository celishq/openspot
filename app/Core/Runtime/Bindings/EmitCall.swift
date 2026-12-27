import Foundation

enum EmitCall: NounCall {
    case emit(event: String, values: [TextBlock.Field])

    static let noun = CommandNoun("emit", verbs: [
        CommandVerb(
            "", "<event> [<name>=<value>...]") { words in
            guard let event = words.rest.first else { return nil }
            do {
                return Self.emit(event: event, values: try Manifest.InputCheck.fields(of: Array(words.rest.dropFirst()), as: .value))
            } catch {
                return CallFault.refused(SpotError.reason(of: error))
            }
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .emit(let name, let given) = self else { return nil }
        guard let runs = context.runs, let spot = context.caller else {
            return { CommandAnswer(errors: "`openspot emit` \(RunCall.runOnly)\n", code: 2) }
        }
        guard let event = spot.events.first(where: { $0.name == name }) else {
            return { CommandAnswer(errors: "\(spot.name) has no event \(name). Declare it in [events.\(name)] of its spot.toml.\n", code: 2) }
        }
        let values: [TextBlock.Field]
        do {
            values = try event.check.checked(given)
        } catch {
            return { CommandAnswer(errors: SpotError.reason(of: error) + "\n", code: 2) }
        }
        let caller = context.request.caller
        return {
            await runs.emit(name, values: values, from: spot, by: caller)
            return CommandAnswer()
        }
    }
}
