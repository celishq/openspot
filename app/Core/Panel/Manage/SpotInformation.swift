import Foundation

public struct SpotInformation: Equatable, Sendable {
    var author: String?
    var version: String?
    var updated: String?
    var signer: String?
    var isEdited = false

    public var facts: [ManageFact] {
        [ManageFact(name: "Author", value: author ?? "No one")]
            + [version.map { ManageFact(name: "Version", value: $0) }, updated.map { ManageFact(name: "Updated", value: $0) }].compactMap { $0 }
    }

    public var signedLine: String {
        if isEdited { return "Edited by you, so updates wait" }
        return signer.map { "Signed by \($0)" } ?? "Not signed: no one vouches for this spot"
    }
}
