import Foundation
import LinkPresentation
import OpenspotCore
import Synchronization
import UniformTypeIdentifiers

struct SpotLinkWeb: LinkWeb {
    private static let iconSide = 256

    @MainActor
    func preview(of url: URL, wait: TimeInterval) async throws -> LinkPage {
        let deadline = Date().addingTimeInterval(wait)
        let provider = LPMetadataProvider()
        provider.timeout = wait
        let metadata = try await provider.startFetchingMetadata(for: url)
        return LinkPage(title: metadata.title, icon: await Self.picture(from: metadata.iconProvider, by: deadline))
    }

    func head(of url: URL, wait: TimeInterval) async throws -> PageHead {
        let request = Self.request(url, wait: wait)
        return try await URLSessionConfiguration.ephemeral.withSession { [request] in
            let (bytes, response) = try await $0.bytes(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200, response.mimeType?.contains("html") == true else { return PageHead() }
            var data = Data()
            for try await byte in bytes.prefix(PageHead.byteLimit) { data.append(byte) }
            return PageHead(html: Self.text(of: data, encoding: response.textEncodingName))
        }
    }

    private static func text(of data: Data, encoding name: String?) -> String {
        let code = name.map { CFStringConvertIANACharSetNameToEncoding($0 as CFString) } ?? kCFStringEncodingInvalidId
        guard code != kCFStringEncodingInvalidId, let text = String(data: data, encoding: String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(code))) else {
            return String(decoding: data, as: UTF8.self)
        }
        return text
    }

    private static func request(_ url: URL, wait: TimeInterval) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: wait)
        request.setValue("Mozilla/5.0 (Macintosh) Openspot", forHTTPHeaderField: "User-Agent")
        return request
    }

    func picture(at url: URL, wait: TimeInterval) async throws -> Data? {
        let request = Self.request(url, wait: wait)
        let (data, response) = try await URLSessionConfiguration.ephemeral.withSession { [request] in try await $0.data(for: request) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return PictureFormat.png(of: data, side: Self.iconSide)
    }

    private static func picture(from provider: NSItemProvider?, by deadline: Date) async -> Data? {
        guard let provider, provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        let answer = Mutex<CheckedContinuation<Data?, Never>?>(nil)
        let finish: @Sendable (Data?) -> Void = { data in answer.withLock { $0.take() }?.resume(returning: data) }
        let data: Data? = await withCheckedContinuation { done in
            answer.withLock { $0 = done }
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in finish(data) }
            DispatchQueue.global().asyncAfter(deadline: .now() + max(deadline.timeIntervalSinceNow, 0)) { finish(nil) }
        }
        return data.flatMap { PictureFormat.png(of: $0, side: iconSide) }
    }
}
