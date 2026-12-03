import Foundation

extension Spot {
    func whys(of accesses: [MacAccess]) -> [MacAccess: String] {
        let described = self.uses.filter { self.descriptions[$0] != nil }.sorted { $0.rawValue < $1.rawValue }
        return Dictionary(uniqueKeysWithValues: accesses.compactMap { access in
            described.first { $0.needs.contains(access) || $0.mayNeed.contains(access) }.flatMap { self.descriptions[$0] }.map { (access, $0) }
        })
    }
}
