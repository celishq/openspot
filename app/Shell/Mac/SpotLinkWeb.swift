import Foundation
import LinkPresentation
import OpenspotCore
import UniformTypeIdentifiers

struct SpotLinkWeb: LinkWeb {
    private static let iconSide = 256

    @MainActor
    func preview(of url: URL, wait: TimeInterval) async throws -> LinkPage {
        let provider = LPMetadataProvider()
        provider.timeout = wait
        let metadata = try await provider.startFetchingMetadata(for: url)
        return LinkPage(title: metadata.title, icon: await Self.picture(from: metadata.iconProvider))
    }

    func picture(at url: URL, wait: TimeInterval) async throws -> Data? {
        var request = URLRequest(url: url, timeoutInterval: wait)
        request.setValue("Mozilla/5.0 (Macintosh) Openspot", forHTTPHeaderField: "User-Agent")
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return PictureFormat.png(of: data, side: Self.iconSide)
    }

    private static func picture(from provider: NSItemProvider?) async -> Data? {
        guard let provider, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        let data: Data? = await withCheckedContinuation { done in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in done.resume(returning: data) }
        }
        return data.flatMap { PictureFormat.png(of: $0, side: iconSide) }
    }
}
