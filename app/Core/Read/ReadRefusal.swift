import Foundation

struct ReadRefusal: LocalizedError, Equatable {
    let reader: String
    let access: MacAccess

    var errorDescription: String? {
        "Openspot can't read \(reader). Allow it in Openspot's settings."
    }
}
