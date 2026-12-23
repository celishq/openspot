import Foundation

struct OpenMessage: Codable, Equatable, Sendable {
    let channel: String
    let version: String
    let until: Date
    var answer: String?
}
