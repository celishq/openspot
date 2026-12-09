import Foundation

public struct TerminalRun {
    public struct End: Equatable, Sendable {
        public let code: Int32
        public let errors: String
    }

    private static let showLimit: TimeInterval = 10
    static let errorLimit = 1 << 20

    public let spot: Spot
    public let handler: String?
    public let input: String?
    let inputs: [TextBlock.Field]
    let settings: [TextBlock.Field]
    let chosen: [String: [String: String]]
    let links: CallLinks?
    let environment: [String: String]?
    let folder: URL?
    let usage: StatsLog?
    let isDryRun: Bool

    public init(spot: Spot, handler: String?, input: String?) {
        self.init(spot: spot, handler: handler, input: input, inputs: [], settings: [], chosen: [:], links: nil, environment: nil, folder: nil)
    }

    init(spot: Spot, handler: String?, input: String?, inputs: [TextBlock.Field], settings: [TextBlock.Field], chosen: [String: [String: String]], links: CallLinks?, environment: [String: String]?, folder: URL?, usage: StatsLog? = nil, isDryRun: Bool = false) {
        self.usage = usage
        self.isDryRun = isDryRun
        self.spot = spot
        self.handler = handler
        self.input = input
        self.inputs = inputs
        self.settings = settings
        self.chosen = chosen
        self.links = links
        self.environment = environment
        self.folder = folder
    }

    var called: String {
        handler ?? (spot.hasSheet ? ScriptEntry.show.name : ScriptEntry.press.name)
    }

    private func message(isInShow: Bool) -> Message {
        var message = isInShow ? ShowEvent.sheet.message(after: inputs) : Message(called, inputs: inputs + (isDryRun ? [Message.dryRun] : []))
        message.given = input
        message.settings = settings
        return message
    }

    private func reason(isInShow: Bool) -> String? {
        isInShow ? ShowEvent.sheet.name : isDryRun ? Message.dryRun.key : nil
    }

    public func start(isolation: isolated (any Actor)? = #isolation, frame: (String) -> Void) async -> End {
        if spot.reachesAccountKey {
            return End(code: 1, errors: "\(spot.name) reaches your account key, so it runs only in the Openspot panel. Open it there.\n")
        }
        let isInShow = called == ScriptEntry.show.name
        if spot.isInline { return await inline(isInShow: isInShow, frame: frame) }
        let callLink = links?.issue(for: spot, request: CallLink.Request(reason: reason(isInShow: isInShow)))
        let process = ScriptProcess(
            spot: spot, sending: message(isInShow: isInShow), limit: isInShow ? Self.showLimit : nil,
            settings: chosen, errorLimit: Self.errorLimit, base: environment, folder: folder
        )
        usage?.track(process, of: spot.id)
        if let links, let callLink { links.attach(process, to: callLink) }
        return await withTaskCancellationHandler {
            do {
                for try await text in process.start() {
                    frame(text)
                }
            } catch {
                if let last = process.failedFrame { frame(last) }
                let code: Int32 = if case .failed(let status, _, _)? = error as? SpotError { status } else { 1 }
                return end(of: error, errors: process.errors, code: code)
            }
            return End(code: 0, errors: process.errors)
        } onCancel: {
            process.stop()
        }
    }

    private func inline(isolation: isolated (any Actor)? = #isolation, isInShow: Bool, frame: (String) -> Void) async -> End {
        let script = InlineScript(spot: spot, api: nil, links: links, limit: Self.showLimit, base: environment ?? ProcessInfo.processInfo.environment)
        defer { script.end() }
        let call = InlineCall(arguments: [called], variables: ["OPENSPOT_ID": spot.id], input: message(isInShow: isInShow).text, limit: isInShow ? Self.showLimit : nil, request: CallLink.Request(reason: reason(isInShow: isInShow)))
        script.send(call)
        let outcome = await withTaskCancellationHandler {
            await call.outcome(limit: isInShow ? Self.showLimit : nil)
        } onCancel: {
            call.cancel()
        }
        switch outcome {
        case .frame(let text):
            if !text.isEmpty { frame(text) }
            return End(code: 0, errors: "")
        case .failed(let error):
            return end(of: error, errors: "")
        case .dropped:
            return End(code: 1, errors: "\(spot.name) ended before it answered.\n")
        }
    }

    private func end(of error: Error, errors: String, code: Int32 = 1) -> End {
        if error as? SpotError == .timedOut { return End(code: 124, errors: errors + "\(spot.name) took too long, so Openspot stopped it.\n") }
        return End(code: code, errors: errors.isEmpty ? SpotRuns.reason(error) + "\n" : errors)
    }
}
