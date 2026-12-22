import Foundation

/// One thing to do on a sheet.
struct Line: Codable, Identifiable, Equatable {
    var id = UUID()
    var text = ""
    var done = false

    var isBlank: Bool { text.allSatisfy(\.isWhitespace) }
}
