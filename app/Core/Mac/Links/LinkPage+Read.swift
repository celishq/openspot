import Foundation

extension LinkPage {
    public static func read(_ url: URL, from web: some LinkWeb, wait: TimeInterval, icon: Bool) async throws -> LinkPage {
        var page = (try? await web.preview(of: url, wait: wait)) ?? LinkPage()
        guard icon else { return LinkPage(title: page.title) }
        guard let site = Site(of: url) else { return page }
        if site.home != url, let icon = try? await web.preview(of: site.home, wait: wait).icon { page.icon = icon }
        guard page.icon == nil else { return page }
        do {
            page.icon = try await web.picture(at: site.favicon, wait: wait)
        } catch let error as URLError where page.title == nil {
            throw SpotError.fault("Openspot cannot read \(site.host): \(error.localizedDescription)")
        } catch {}
        return page
    }
}
