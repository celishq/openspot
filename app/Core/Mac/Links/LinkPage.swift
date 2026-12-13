import Foundation

public struct LinkPage: Codable, Equatable, Sendable {
    public var url: String
    public var title: String?
    public var icon: Data?
    public var image: Data?

    public init(url: String, title: String? = nil, icon: Data? = nil, image: Data? = nil) {
        self.url = url
        self.title = title
        self.icon = icon
        self.image = image
    }
}
