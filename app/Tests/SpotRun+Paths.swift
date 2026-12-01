import Foundation
@testable import OpenspotCore

@MainActor
extension SpotRun {
    @discardableResult
    func drop(paths: [String]) -> Bool {
        drop(Thing(files: FileKinds.Disk().read(paths)))
    }
}
