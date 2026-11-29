import Foundation
@testable import OpenspotCore

@MainActor
extension SpotRun {
    @discardableResult
    func drop(paths: [String]) -> Bool {
        drop(Subject(files: FileKinds.Disk().read(paths)))
    }
}
