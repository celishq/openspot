import Foundation

public enum HostSheet: Equatable, Sendable {
    case review(ReviewSpot)
    case fault(FaultSpot)
    case shareSetup(ShareSetup)
    case shared(SharedSpot)
    case alert(AlertSheet)

    func answer(_ arguments: [String], input: String?, base: [String: String]? = nil) async throws -> HostAnswer {
        switch self {
        case .review(let review): HostAnswer(frame: try review.answer(arguments))
        case .fault(let fault): try await fault.answer(arguments, base: base)
        case .shareSetup(let setup): try await setup.answer(arguments, input: input)
        case .shared(let shared): try await shared.answer(arguments)
        case .alert(let alert): try await alert.answer(arguments, input: input)
        }
    }
}
