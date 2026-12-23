import Foundation

public enum SiteReach: Equatable, Sendable {
    case anySite
    case sites(Set<String>)

    public static let nowhere = SiteReach.sites([])

    func allows(_ host: String) -> Bool {
        guard case .sites(let sites) = self else { return true }
        let host = host.lowercased()
        return sites.contains { site in
            let site = site.lowercased()
            return host == site || host == site.prefix { $0 != ":" }
        }
    }

    func joined(with other: SiteReach) -> SiteReach {
        guard case .sites(let mine) = self, case .sites(let theirs) = other else { return .anySite }
        return .sites(mine.union(theirs))
    }

    func covers(_ other: SiteReach) -> Bool {
        guard case .sites(let mine) = self else { return true }
        guard case .sites(let theirs) = other else { return false }
        return theirs.isSubset(of: mine)
    }
}
