import Foundation
import LinkPresentation
import OpenspotCore
import UniformTypeIdentifiers

struct SpotLinks: MacLinks {
    static let capability = Capability(name: "links", limit: 60)
    private static let iconSide = 256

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
            try JSONDecoder().decode(Answer.self, from: try Self.capability.call(request))
        }
        if let failure = answer.failure { throw SpotError.fault(failure) }
        return answer.page ?? LinkPage(url: url.absoluteString)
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
        var page = (try? await preview(of: request.url, wait: request.wait)) ?? LinkPage(url: request.url.absoluteString)
        guard request.icon else {
            page.icon = nil
            return Answer(page: page)
        }
        if let home = home(of: request.url), home != request.url, let icon = try? await preview(of: home, wait: request.wait).icon {
            page.icon = icon
        }
        guard page.icon == nil else { return Answer(page: page) }
        do {
            page.icon = try await favicon(of: request.url, wait: request.wait)
        } catch let error as URLError where page.title == nil {
            return Answer(failure: "Openspot cannot read \(request.url.host() ?? request.url.absoluteString): \(error.localizedDescription)")
        } catch {}
        return Answer(page: page)
    }

    private static func home(of url: URL) -> URL? {
        guard let scheme = url.scheme, let host = url.host() else { return nil }
        return URL(string: "\(scheme)://\(host)/")
    }

    @MainActor
    private static func preview(of url: URL, wait: TimeInterval) async throws -> LinkPage {
        let provider = LPMetadataProvider()
        provider.timeout = wait
        let metadata = try await provider.startFetchingMetadata(for: url)
        let icon = await picture(from: metadata.iconProvider)
        return LinkPage(url: (metadata.url ?? url).absoluteString, title: metadata.title, icon: icon)
    }

    private static func favicon(of url: URL, wait: TimeInterval) async throws -> Data? {
        guard let address = home(of: url)?.appendingPathComponent("favicon.ico") else { return nil }
        var request = URLRequest(url: address, timeoutInterval: wait)
        request.setValue("Mozilla/5.0 (Macintosh) Openspot", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return PictureFormat.png(of: data, side: iconSide)
    }

    private static func picture(from provider: NSItemProvider?) async -> Data? {
        guard let provider, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        let data: Data? = await withCheckedContinuation { done in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in done.resume(returning: data) }
        }
        return data.flatMap { PictureFormat.png(of: $0, side: iconSide) }
    }

    private static func encoded(_ answer: Answer) -> Data {
        (try? JSONEncoder().encode(answer)) ?? Data()
    }
}
