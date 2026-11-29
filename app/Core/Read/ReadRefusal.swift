import Foundation

struct ReadRefusal: Equatable {
    let reader: String
    let access: MacAccess

    var error: SpotError {
        .failed(1, "Openspot can't read \(reader). Allow it in Openspot's settings.", fix: access.pane)
    }
}
