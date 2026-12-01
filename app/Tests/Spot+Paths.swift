import Foundation
@testable import OpenspotCore

extension Spot {
    func takes(paths: [String]) -> Bool {
        takes(Thing(files: FileKinds.Disk().read(paths)))
    }
}
