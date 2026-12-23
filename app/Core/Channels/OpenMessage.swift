import Foundation

struct OpenMessage: Codable, Equatable, Sendable {
    let channel: String
    let version: String
    let until: Date
    let waitsUntil: Date?
    var answer: KeptAnswer?
    var isAnswered = false

    var answerEnd: Date {
        waitsUntil ?? until
    }
}
