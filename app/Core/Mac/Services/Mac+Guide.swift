import Foundation

extension Mac {
    func readGuide() throws -> Guide {
        guard let file = guide else { throw SpotError.fault("This copy of Openspot has no guide. Install Openspot again.") }
        return Guide(text: try String(contentsOf: file, encoding: .utf8))
    }
}
