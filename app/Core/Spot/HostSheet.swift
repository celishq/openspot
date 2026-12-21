import Foundation

public enum HostSheet: Equatable, Sendable {
    case review(ReviewSpot)
    case fault(FaultSpot)
    case accountSheet(AccountSheet)
    case shared(SharedSpot)

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        switch self {
        case .review(let review): HostAnswer(frame: try review.answer(arguments))
        case .fault: HostAnswer(frame: "")
        case .accountSheet(let sheet): try await sheet.answer(arguments, input: input)
        case .shared(let shared): try await shared.answer(arguments)
        }
    }
}
