import Foundation

/// The Files spot: the new files of the person's folders as an attachment, and a sheet of recent files that a search
/// narrows. It looks only in those folders.
///
/// Until the person first opens it, it reads only the folders of screenshots and screen recordings that macOS does not
/// guard, since macOS asks for each guarded one: that first open keeps Downloads, Desktop, Documents and the capture
/// folders as the person's folders.
struct Files {
    let disk: Disk
    let index: Index
    let programs: Programs
    let home: String
    let data: String
    let now: Date
    /// The folder where macOS saves a screenshot (`location-screenshot`) or a recording (`location-screenrecording`).
    let capture: (String) -> String?

    /// Answers one call, and gives what to print.
    func answer(_ call: Call) -> String {
        switch call.word {
        case "show":
            if call.value("openspot.event") == "openspot.panel.open" { offer(call); return "" }
            let folders = begin(call)
            return list(Search(""), folders: folders)
        case "openspot.folder.change": offer(call)
        case "openspot.sheet.text": return list(Search(call.value("openspot.value") ?? ""), folders: call.values("setting.folders"))
        case "press":
            let item = call.value("openspot.item") ?? ""
            if item == Self.adding { addFolder(to: call.values("setting.folders")); return "" }
            programs.run("open", [item == "spotlight" ? "x-apple.systempreferences:com.apple.Spotlight-Settings.extension" : item], input: nil)
        default: break
        }
        return ""
    }

    private static let adding = "add-folder"

    /// Asks the person for a folder, and keeps it after the others. Cancel changes nothing.
    private func addFolder(to folders: [String]) {
        let picked = programs.output(of: "openspot", ["folder", "pick"]).trimmingCharacters(in: .newlines)
        guard !picked.isEmpty, !folders.contains(picked) else { return }
        keep(folders + [picked])
    }

    private func keep(_ folders: [String]) {
        programs.run("openspot", ["setting", "set", "folders", folders.joined(separator: "\n")], input: nil)
    }

    /// Keeps the default folders on the first open, when the person has chosen none, and gives the person's folders.
    private func begin(_ call: Call) -> [String] {
        let chosen = call.values("setting.folders")
        guard !FileManager.default.fileExists(atPath: mark) else { return chosen }
        FileManager.default.createFile(atPath: mark, contents: Data())
        guard Set(chosen).isSubset(of: unguardedCaptures) else { return chosen }
        var kept: [String] = []
        let places = [home + "/Downloads", home + "/Desktop", home + "/Documents", capturing("location-screenshot"), capturing("location-screenrecording")]
        for place in places where !kept.contains(place) { kept.append(place) }
        keep(kept)
        return kept
    }

    private var mark: String { (data as NSString).appendingPathComponent("opened") }

    private func capturing(_ key: String) -> String {
        var folder = capture(key) ?? capture("location") ?? home + "/Desktop"
        if folder.hasPrefix("~") { folder = home + folder.dropFirst() }
        while folder.count > 1, folder.hasSuffix("/") { folder.removeLast() }
        return folder
    }

    /// The folders of screenshots and screen recordings that macOS does not guard, which Files watches before the person
    /// first opens it: Downloads, Desktop and Documents wait for that open.
    private var unguardedCaptures: [String] {
        let guarded = ["Downloads", "Desktop", "Documents"].map { home + "/" + $0 }
        let folders = [capturing("location-screenshot"), capturing("location-screenrecording")]
        return Array(Set(folders.filter { folder in !guarded.contains { folder == $0 || folder.hasPrefix($0 + "/") } })).sorted()
    }

    /// Puts each file that came into one of the person's folders within the setting `within` in the panel's field, each as an attachment of its own for the time it has left, or past 6 all as one attachment for the time the newest has left.
    /// Before the first open it keeps the unguarded capture folders as the setting, since Files reads only what that holds.
    private func offer(_ call: Call) {
        let within = call.value("setting.within").flatMap(seconds) ?? 120
        let chosen = call.values("setting.folders")
        if chosen.isEmpty, !FileManager.default.fileExists(atPath: mark), !unguardedCaptures.isEmpty { return keep(unguardedCaptures) }
        let new = children(of: chosen)
            .filter { $0.stamp.added >= now.addingTimeInterval(-within) }
            .sorted { $0.stamp.added > $1.stamp.added }
        guard !new.isEmpty else { return }
        let left = { (file: (path: String, stamp: Stamp)) in "\(max(1, Int((within - now.timeIntervalSince(file.stamp.added)).rounded(.up))))" }
        guard new.count <= 6 else {
            programs.run("openspot", ["attachment", "add", "--for", left(new[0])] + new.map { "file=\($0.path)" }, input: nil)
            return
        }
        for file in new.reversed() { programs.run("openspot", ["attachment", "add", "--for", left(file), "file=\(file.path)"], input: nil) }
    }

    /// The seconds of a time such as `2 minutes`, or of a plain number, which older settings hold.
    private func seconds(_ time: String) -> Double? {
        let words = time.split(separator: " ")
        guard let count = words.first.flatMap({ Double($0) }) else { return nil }
        return words.last?.hasPrefix("minute") == true ? count * 60 : count
    }

    /// A notice when a search can't use Spotlight, and the 50 best files: the best fit of the search
    /// first, then the newest, then the shortest path, and clutter after all others. With none to show, a row that adds a folder.
    private func list(_ search: Search, folders: [String]) -> String {
        var rows = Rows()
        let clutter = Clutter(disk: disk, roots: folders)
        let isClutter = { (path: String, opened: Date?) in opened == nil && clutter.holds(path) }
        let found: [(path: String, stamp: Stamp)]
        if search.isEmpty {
            let recent = children(of: folders).sorted { max($0.stamp.added, $0.stamp.modified) > max($1.stamp.added, $1.stamp.modified) }.prefix(200)
            let downloaded = search.from == nil ? [] : index.downloaded(in: folders, limit: 300)
            found = unique(opening(Array(recent)) + dated(index.opened(withinDays: 14, in: folders, limit: 300) + downloaded)).filter { !isClutter($0.path, $0.stamp.opened) }
        } else {
            let named = named(search, in: folders, isClutter: isClutter)
            if named.isEmpty, !index.isOn(for: folders.first ?? home) {
                rows.notice("spotlight", title: "Spotlight indexing is off", detail: "Files searches only the top of your folders. Turn on indexing in System Settings.", icon: "exclamationmark.magnifyingglass")
                found = opening(children(of: folders))
            } else {
                found = dated(named)
            }
        }
        let ranked = found.filter { search.fits(source: disk.source(of: $0.path)) }.compactMap { file -> (path: String, isLast: Bool, rank: Int, latest: (word: String, date: Date))? in
            guard let rank = search.rank((file.path as NSString).lastPathComponent) else { return nil }
            return (file.path, isClutter(file.path, file.stamp.opened), rank, file.stamp.latest)
        }
        let best = ranked.sorted {
            if $0.isLast != $1.isLast { return $1.isLast }
            if $0.rank != $1.rank { return $0.rank > $1.rank }
            if $0.latest.date != $1.latest.date { return $0.latest.date > $1.latest.date }
            return $0.path.count < $1.path.count
        }.prefix(50)
        if best.isEmpty, !search.isEmpty || folders.isEmpty {
            rows.notice(Self.adding, title: "Add a folder to search…", detail: "Files looks only in the folders of its Settings", icon: "folder.badge.plus")
        }
        for file in best {
            rows.file(file.path, detail: "\(file.latest.word) \(ago(file.latest.date)) · \(place(of: file.path))")
        }
        return rows.text
    }

    /// The first 500 files that fit a search, then up to 500 that lie in clutter. A folder of dependencies can hold most of
    /// the matches of a common word, so it reads on past them.
    private func named(_ search: Search, in folders: [String], isClutter: (String, Date?) -> Bool) -> [Hit] {
        var first: [Hit] = []
        var last: [Hit] = []
        for hit in index.named(search.spotlightTerms, in: folders) where isKept(hit.path) {
            if !isClutter(hit.path, hit.opened) {
                first.append(hit)
                if first.count == 500 { break }
            } else if last.count < 500 {
                last.append(hit)
            }
        }
        return first + last
    }

    /// The files and folders right inside some folders that a person looks for, with their dates.
    private func children(of folders: [String]) -> [(path: String, stamp: Stamp)] {
        dated(folders.flatMap { disk.children(of: $0) })
    }

    private func dated(_ paths: [String]) -> [(path: String, stamp: Stamp)] {
        dated(paths.map { Hit(path: $0, opened: nil) })
    }

    /// The files that a person looks for, with their dates, and the opened date that Spotlight gave with each one.
    private func dated(_ hits: [Hit]) -> [(path: String, stamp: Stamp)] {
        hits.filter { isKept($0.path) }.compactMap { hit in
            disk.stamp(of: hit.path).map { stamp in
                var stamp = stamp
                stamp.opened = hit.opened
                return (hit.path, stamp)
            }
        }
    }

    /// The files with the last time the person opened each one, which Spotlight gives a file at a time.
    private func opening(_ files: [(path: String, stamp: Stamp)]) -> [(path: String, stamp: Stamp)] {
        files.map { file in
            var stamp = file.stamp
            stamp.opened = index.lastOpened(file.path)
            return (file.path, stamp)
        }
    }

    private func unique(_ files: [(path: String, stamp: Stamp)]) -> [(path: String, stamp: Stamp)] {
        var seen = Set<String>()
        return files.filter { seen.insert($0.path).inserted }
    }

    /// Whether a path is one a person looks for: none in ~/Library, in a hidden folder, inside a package such as an app,
    /// and no download that is still coming.
    private func isKept(_ path: String) -> Bool {
        let hidden = [home + "/Library/", "/.", ".app/", ".bundle/", ".framework/"]
        let coming = [".crdownload", ".download", ".part"]
        return !hidden.contains { path.contains($0) } && !coming.contains { path.hasSuffix($0) }
    }

    private func ago(_ date: Date) -> String {
        let seconds = Int(now.timeIntervalSince(date))
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(seconds / 60) min ago" }
        if seconds < 86400 { return "\(seconds / 3600) h ago" }
        return "\(seconds / 86400) d ago"
    }

    private func place(of path: String) -> String {
        let folder = (path as NSString).deletingLastPathComponent
        return folder.hasPrefix(home) ? "~" + folder.dropFirst(home.count) : folder
    }
}
