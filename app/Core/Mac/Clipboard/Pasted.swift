import Foundation

public enum Pasted: Sendable, Equatable {
    case text(String)
    case file(URL)
}
