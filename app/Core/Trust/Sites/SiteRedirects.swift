import Foundation

final class SiteRedirects: NSObject, URLSessionTaskDelegate {
    private let reach: SiteReach

    init(within reach: SiteReach) {
        self.reach = reach
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? {
        guard let host = request.url?.host(), host == task.originalRequest?.url?.host() || reach.allows(host) else { return nil }
        return request
    }
}
