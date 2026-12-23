import Foundation

final class PictureRedirects: NSObject, URLSessionTaskDelegate {
    private let sites: [String]

    init(sites: [String]) {
        self.sites = sites
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? {
        guard let host = request.url?.host(), SiteProxy.allows(host, in: sites) else { return nil }
        return request
    }
}
