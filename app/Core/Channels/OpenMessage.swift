import Foundation

struct OpenMessage: Codable, Equatable, Sendable {
    let channel: String
    let gift: String
    let until: Date
}
