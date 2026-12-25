import Foundation

extension LinkPage {
    public static func read(_ url: URL, from web: some LinkWeb, wait: TimeInterval, icon: Bool, now: @escaping @Sendable () -> Date = { Date() }) async throws -> LinkPage {
        let deadline = now().addingTimeInterval(wait)
        var page: LinkPage
        do {
            page = try await web.preview(of: url, wait: wait)
        } catch {
            throw SpotError.fault("Openspot cannot read \(url.host() ?? url.absoluteString): \(error.localizedDescription)")
        }
        guard icon else { return LinkPage(title: page.title) }
        guard let site = Site(of: url) else { return page }
        let left = { deadline.timeIntervalSince(now()) }
        if site.home != url, left() > 0, let icon = try? await web.preview(of: site.home, wait: left()).icon { page.icon = icon }
        if page.icon == nil, left() > 0 { page.icon = try? await web.picture(at: site.favicon, wait: left()) }
        return page
    }
}
