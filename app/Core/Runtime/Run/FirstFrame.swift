import Foundation

@MainActor
final class FirstFrame {
    private var waiting: ((Result<CallAnswer, Error>) -> Void)?
    private let takesOnlyForm: Bool

    init(takesOnlyForm: Bool = false, _ waiting: @escaping (Result<CallAnswer, Error>) -> Void) {
        self.takesOnlyForm = takesOnlyForm
        self.waiting = waiting
    }

    @discardableResult
    func take(_ frame: Frame) -> Bool {
        guard let waiting, !frame.isMark, frame.isForm || !takesOnlyForm else { return false }
        self.waiting = nil
        if !frame.isForm {
            waiting(.success(frame.isPicture || !frame.items.isEmpty ? .shown : .done))
        } else if let form = ItemForm(output: frame) {
            waiting(.success(.form(form)))
        } else {
            waiting(.failure(SpotError.badForm))
        }
        return true
    }

    func end(_ answer: CallAnswer) {
        guard let waiting else { return }
        self.waiting = nil
        waiting(.success(answer))
    }
}
