import Foundation

public enum HostSheet: Equatable, Sendable {
    case review(ReviewSpot)
    case fault(FaultSpot)
    case shareSetup(ShareSetup)
    case shared(SharedSpot)
    case request(RequestSheet)

    func answer(_ arguments: [String], input: String?, base: [String: String]? = nil) async throws -> HostAnswer {
        switch self {
        case .review(let review): HostAnswer(frame: try review.answer(arguments))
        case .fault(let fault): try await fault.answer(arguments, base: base)
        case .shareSetup(let setup): try await setup.answer(arguments, input: input)
        case .shared(let shared): try await shared.answer(arguments)
        case .request(let request): try await request.answer(arguments, input: input)
        }
    }
}
