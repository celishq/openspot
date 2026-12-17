import Foundation

extension LinkPage {
    public static func read(_ url: URL, from web: some LinkWeb, wait: TimeInterval, icon: Bool) async throws -> LinkPage {
        var page = (try? await web.preview(of: url, wait: wait)) ?? LinkPage()
        guard icon else { return LinkPage(title: page.title) }
        guard let home = home(of: url) else { return page }
        if home != url, let icon = try? await web.preview(of: home, wait: wait).icon { page.icon = icon }
        guard page.icon == nil else { return page }
        do {
            page.icon = try await web.picture(at: home.appendingPathComponent("favicon.ico"), wait: wait)
        } catch let error as URLError where page.title == nil {
            throw SpotError.fault("Openspot cannot read \(url.host() ?? url.absoluteString): \(error.localizedDescription)")
        } catch {}
        return page
    }

    private static func home(of url: URL) -> URL? {
        guard let scheme = url.scheme, let host = url.host() else { return nil }
        return URL(string: "\(scheme)://\(host)/")
    }
}
