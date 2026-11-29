import Foundation
@testable import OpenspotCore

extension Spot {
    func takes(paths: [String]) -> Bool {
        takes(Subject(files: FileKinds.Disk().read(paths)))
    }
}
