import Foundation
import OpenspotCore

struct SpotLinks: MacLinks {
    static let capability = Capability(name: "links")
    private static let queueLimit: TimeInterval = 60

    private struct Request: Codable {
        let url: URL
        let wait: TimeInterval
        let icon: Bool
    }

    private struct Answer: Codable {
        var page: LinkPage?
        var failure: String?
    }

    func read(_ url: URL, wait: TimeInterval, icon: Bool) async throws -> LinkPage {
        let request = try JSONEncoder().encode(Request(url: url, wait: wait, icon: icon))
        let answer = try await SpotBlocking.run {
            try JSONDecoder().decode(Answer.self, from: try Self.capability.call(request, within: Self.queueLimit + wait))
        }
        if let failure = answer.failure { throw SpotError.fault(failure) }
        return answer.page ?? LinkPage()
    }

    static func serve() -> Never {
        capability.serve(runMain: runLoop) { data in
            guard let request = try? JSONDecoder().decode(Request.self, from: data) else {
                return encoded(Answer(failure: "Openspot sent its links helper a request it cannot read."))
            }
            return encoded(await answer(to: request))
        }
    }

    private static func runLoop() -> Never {
        while true { RunLoop.main.run() }
    }

    private static func answer(to request: Request) async -> Answer {
        do {
            return Answer(page: try await LinkPage.read(request.url, from: SpotLinkWeb(), wait: request.wait, icon: request.icon))
        } catch {
            return Answer(failure: (error as? SpotError)?.reason ?? error.localizedDescription)
        }
    }

    private static func encoded(_ answer: Answer) -> Data {
        (try? JSONEncoder().encode(answer)) ?? Data()
    }
}
