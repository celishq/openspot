import Foundation

public enum SpotError: Error, Equatable, Sendable {
    case timedOut
    case tooLarge
    case failed(Int32, String, fix: URL? = nil)
    case badState
    case badForm
    case badMetric
    case fault(String)
    case missing(String, input: String, article: String)

    public var reason: String {
        switch self {
        case .timedOut: "It took too long."
        case .tooLarge: "It printed more than 32 MB in one frame."
        case .failed(let code, "", _): "It stopped with code \(code)."
        case .failed(_, let message, _): message
        case .badState: "It sent a state Openspot cannot read."
        case .badForm: "It sent a form Openspot cannot read."
        case .badMetric: "It sent a metric Openspot cannot read."
        case .fault(let fault): fault
        case .missing(let owner, let input, let article): "\(owner) needs \(input), which is \(article)."
        }
    }

    func taking(_ printed: SpotError?) -> SpotError {
        guard case .failed(let code, _, let given) = self, case .failed(_, let message, let fix)? = printed else { return self }
        return .failed(code, message, fix: fix ?? given)
    }

    public static func reason(of error: Error) -> String {
        (error as? SpotError)?.reason ?? error.localizedDescription
    }

    public static func line(of error: Error, by name: String) -> String {
        switch error as? SpotError {
        case .failed(_, let message, _) where !message.isEmpty: message
        case .timedOut: "\(name) took too long, so Openspot stopped it."
        case .tooLarge: "\(name) printed more than 32 MB in one frame, so Openspot stopped it."
        case let error?: "\(name) failed. \(error.reason)"
        case nil: "\(name) failed. \(error.localizedDescription)"
        }
    }
}
