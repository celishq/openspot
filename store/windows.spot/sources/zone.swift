import Foundation

/// A zone of the screen that the person saves: an action of the spot, its name and its area. A new one has no id yet.
/// Openspot keeps the area as the value of the action, and hands it over on each press.
struct Zone {
    var id: String?
    var name: String
    var area: Area?
}
