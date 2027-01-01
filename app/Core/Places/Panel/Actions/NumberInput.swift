import Foundation

struct NumberInput: Equatable, Sendable {
    let name: String
    let pattern: AnswerPattern?
    let isOnly: Bool
    let isRequired: Bool
}
