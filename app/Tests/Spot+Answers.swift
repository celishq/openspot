import Foundation
@testable import OpenspotCore

@MainActor
extension Spot {
    private func output(_ handler: String, input: String? = nil, timeout: TimeInterval) async throws -> Frame {
        let message = (input ?? "") + TestSettings.text
        let runs = SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers)
        runs.take(settings: TestSettings.values.map { KeptSetting(spot: self.id, key: $0.key, value: $0.value) })
        return Frame(known: try await runs.answer(of: self, handler, input: message.isEmpty ? nil : message, limit: timeout), kinds: self.kinds)
    }

    func state(timeout: TimeInterval) async throws -> SpotState {
        guard showsState else { return headerState }
        return try state(of: try await output(ScriptEntry.show.name, timeout: timeout))
    }

    func opened(timeout: TimeInterval) async throws -> (spot: Spot, state: SpotState) {
        guard showsState else { return (self, headerState) }
        let output = try await output(ScriptEntry.show.name, timeout: timeout)
        return (taking(output), try state(of: output))
    }

    func items(query: String = "", input: String? = nil, page: String? = nil, timeout: TimeInterval) async throws -> Frame {
        var message = query.isEmpty ? Message(ScriptEntry.show.name) : ShowEvent.typed(query, inSheet: !self.triggers.search).message()
        if let page { message.inputs.append(.init(key: "openspot.route", value: page)) }
        message.given = input
        let text = message.text
        return try await output(message.handler, input: text?.isEmpty == true ? nil : text, timeout: timeout)
    }

    func answer(_ handler: String, input: String? = nil, timeout: TimeInterval) async throws -> Frame {
        try await output(handler, input: input, timeout: timeout)
    }

    func sheetFaults(timeout: TimeInterval) async throws -> [String] {
        FrameCheck(text: try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: self, ScriptEntry.show.name, limit: timeout)).sheetFaults
    }

    private func message(_ action: CommandAction, item: SpotItem?, inputs: [TextBlock.Field] = []) -> Message {
        Message(action.callName, inputs: (item.map { [.init(key: "openspot.item", value: $0.run)] } ?? []) + inputs)
    }

    func form(_ action: CommandAction, item: SpotItem?, timeout: TimeInterval) async throws -> ItemForm {
        let message = message(action, item: item)
        guard let form = ItemForm(output: try await output(message.handler, input: message.text, timeout: timeout)) else { throw SpotError.badForm }
        return form
    }

    func submit(_ action: CommandAction, item: SpotItem?, draft: FormDraft, page: String? = nil, timeout: TimeInterval) async throws {
        let message = message(action, item: item, inputs: (page.map { [.init(key: "openspot.route", value: $0)] } ?? []) + draft.inputs)
        _ = try await output(message.handler, input: message.text, timeout: timeout)
    }

    func perform(_ handler: String, input: String? = nil, page: String? = nil, timeout: TimeInterval) async throws {
        let route = page.map { "input.openspot.route=\($0)\n" } ?? ""
        _ = try await output(handler, input: route + (input ?? ""), timeout: timeout)
    }

    func hook(_ handler: String, card: String, origin: String) async -> Bool {
        let runs = SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers)
        let answer = await withCheckedContinuation { continuation in
            if let now = runs.answer(handler, of: self, card: card, origin: origin, later: { continuation.resume(returning: !$0.isEmpty) }) {
                continuation.resume(returning: !now.isEmpty)
            }
        }
        withExtendedLifetime(runs) {}
        return answer
    }

    func read(timeout: TimeInterval) async throws -> MetricValue {
        guard let value = MetricValue(output: try await output(ScriptEntry.show.name, timeout: timeout)) else { throw SpotError.badMetric }
        return value
    }
}

extension ScanResult {
    var metrics: [Spot] {
        scripts.filter { $0.triggers.every != nil }
    }
}
