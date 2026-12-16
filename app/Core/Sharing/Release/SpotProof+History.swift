import Foundation

extension SpotProof {
    public func history(of authors: [Author], now: Date) -> SignedHistory {
        SignedHistory(authors: authors, runs: runs(of: authors, now: now), releases: releases(of: authors, now: now))
    }

    private func runs(of authors: [Author], now: Date) -> [SignedRun] {
        var groups: [[Release]] = []
        for release in releases {
            if groups.last?.last?.account == release.account {
                groups[groups.count - 1].append(release)
            } else {
                groups.append([release])
            }
        }
        return groups.map { group in
            let account = group[0].account
            let author = authors.first { $0.account == account } ?? Author(account: account, handle: group.last?.handle, chop: .plain)
            let line = "\(Author.signed(group.map(\.version))) · \(Self.day(of: group[group.count - 1], now: now))"
            return SignedRun(author: author, line: line, isOwner: account == owner.id)
        }
    }

    private func releases(of authors: [Author], now: Date) -> [SignedRelease] {
        let firstOwned = releases.firstIndex { $0.account == owner.id }
        let listed = releases.enumerated().map { index, release in
            let before = index == 0 ? nil : releases[index - 1]
            let note: String? = if let before, before.account != release.account {
                "\(index == firstOwned ? "Forked from" : "A change on") \(name(of: before.account, handle: before.handle, in: authors)) Version \(before.version)"
            } else if Self.lead(of: release) != before.flatMap(Self.lead) {
                Self.lead(of: release)
            } else {
                nil
            }
            return (release, note, index == firstOwned && index > 0)
        }
        return listed.reversed().map { release, note, isFork in
            let author = authors.first { $0.account == release.account } ?? Author(account: release.account, handle: release.handle, chop: .plain)
            return SignedRelease(
                author: author, version: release.version, line: "Version \(release.version) · \(Self.day(of: release, now: now))", note: note,
                isFork: isFork, isOwner: release.account == owner.id
            )
        }
    }

    private func name(of account: String, handle: String?, in authors: [Author]) -> String {
        authors.first { $0.account == account }?.name ?? Author(account: account, handle: handle, chop: .plain).name
    }

    private static func lead(of release: Release) -> String? {
        release.event.content.split(separator: "\n").first.map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
    }

    private static func day(of release: Release, now: Date) -> String {
        let calendar = Calendar.current
        let date = Date(timeIntervalSince1970: TimeInterval(release.event.createdAt))
        let style = Date.FormatStyle(locale: Locale(identifier: "en_GB"), calendar: calendar, timeZone: calendar.timeZone).day().month(.abbreviated)
        return calendar.component(.year, from: date) == calendar.component(.year, from: now) ? date.formatted(style) : date.formatted(style.year())
    }
}
