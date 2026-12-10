import Foundation
import Observation

@MainActor
@Observable
public final class LibraryFlash {
    public private(set) var changed: SpotPlacement?
    public private(set) var flashes = 0

    func flash(_ card: SpotPlacement) {
        if card != changed { changed = card }
        flashes += 1
    }
}
