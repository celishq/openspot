import Foundation

extension SpotProof {
    public func runs(of authors: [Author], now: Date) -> [SignedRun] {
        var groups: [[Release]] = []
        for release in releases {
            if groups.last?.last?.account == release.account {
                groups[groups.count - 1].append(release)
            } else {
                groups.append([release])
            }
        }
        let firstOwned = groups.firstIndex { $0[0].account == owner.id }
        return groups.enumerated().map { index, group in
            let account = group[0].account
            let author = authors.first { $0.account == account } ?? Author(account: account, handle: group.last?.handle, chop: .plain)
            var words = [Author.signed(group.map(\.version))]
            if index > 0, let before = groups[index - 1].last {
                let source = authors.first { $0.account == before.account }?.name ?? Author(account: before.account, handle: before.handle, chop: .plain).name
                words.append("\(index == firstOwned ? "forked from" : "a change on") \(source) Version \(before.version)")
            }
            words.append(Self.day(of: group[group.count - 1], now: now))
            return SignedRun(author: author, versions: group.map(\.version), line: words.joined(separator: " · "), isOwner: account == owner.id)
        }
    }

    private static func day(of release: Release, now: Date) -> String {
        let calendar = Calendar.current
        let date = Date(timeIntervalSince1970: TimeInterval(release.event.createdAt))
        let style = Date.FormatStyle(locale: Locale(identifier: "en_GB"), calendar: calendar, timeZone: calendar.timeZone).day().month(.abbreviated)
        return calendar.component(.year, from: date) == calendar.component(.year, from: now) ? date.formatted(style) : date.formatted(style.year())
    }
}
