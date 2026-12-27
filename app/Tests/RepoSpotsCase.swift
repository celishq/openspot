import XCTest
@testable import OpenspotCore

class RepoSpotsCase: XCTestCase {
    var examples: URL {
        Repo.root.appendingPathComponent("examples")
    }

    var store: URL {
        examples.deletingLastPathComponent().appendingPathComponent("store")
    }

    var storeScan: ScanResult {
        get throws {
            try SpotsFolder(url: store).scan()
        }
    }

    func shipped(_ name: String) throws -> Spot {
        try XCTUnwrap(scan.spots.first { $0.name == name })
    }

    func source(of name: String) -> URL {
        let shipped = store.appendingPathComponent("\(name).spot")
        return FileManager.default.fileExists(atPath: shipped.path) ? shipped : examples.appendingPathComponent("\(name).spot")
    }

    func spot(named name: String) throws -> Spot {
        try XCTUnwrap(try (storeScan.spots + SpotsFolder(url: examples).scan().spots).first { $0.name == name })
    }

    func built(_ name: String) async throws -> (folder: URL, program: URL) {
        let folder = try temporaryFolder(named: "openspot-\(name)-\(UUID().uuidString)")
        let program = folder.appendingPathComponent(name)
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/swiftc"), arguments: ["-o", program.path, source(of: name).appendingPathComponent("\(name).swift").path], base: TestEnvironment.values)
        return (folder, program)
    }

    var scan: ScanResult {
        get throws {
            var scan = try SpotsFolder(url: store, core: Repo.root.appendingPathComponent("core")).scan()
            scan.addSettings(in: ConfigFile(url: FileManager.default.temporaryDirectory.appendingPathComponent("openspot-samples/config.toml")))
            return scan
        }
    }

    func runSpot(_ script: URL, _ arguments: [String], input: String = "", environment: [String: String]) throws -> (code: Int32, output: String, errors: String) {
        try script.run(arguments, environment: environment, input: input)
    }

    func withPrivateHome(_ more: [String: String] = [:], settings: [String: String] = [:], _ body: (URL) async throws -> Void) async throws {
        let folder = try temporaryFolder()
        let tools = folder.appendingPathComponent("tools")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("home"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        for (name, script) in [
            ("pbcopy", "echo pbcopy >> '\(folder.path)/direct'; cat > '\(folder.path)/clipboard'"),
            ("pbpaste", "echo pbpaste >> '\(folder.path)/direct'; cat '\(folder.path)/clipboard' 2>/dev/null"),
            ("open", "printf '%s\\n' \"$*\" > '\(folder.path)/file-open'; [ \"$1\" = -R ] && shift; echo \"$1\" > '\(folder.path)/opened'"),
            ("curl", Self.fakeCurl(log: folder.appendingPathComponent("fetched").path)),
            ("gh", Self.fakeGh(answer: folder.appendingPathComponent("gh-answer").path)),
            ("osascript", Self.sandboxedOsascript),
            ("openspot", Self.fakeOpenspot(in: folder)),
            ("say", "exit 0")
        ] {
            let tool = tools.appendingPathComponent(name)
            try "#!/bin/sh\n\(script)\n".writeScript(to: tool)
        }
        let home: [String: String] = [
            "HOME": folder.appendingPathComponent("home").path,
            "TMPDIR": folder.path + "/",
            "PATH": "\(tools.path):/usr/bin:/bin",
            "APP_FOLDERS": folder.appendingPathComponent("Applications").path
        ]
        try await TestEnvironment.with(home.merging(more) { _, new in new }) {
            try await TestSettings.with(settings) { try await body(folder) }
        }
    }

    static let sandboxedOsascript = """
        for word in "$@"; do
          case "$word" in
            *'tell application'*|*'Application('*) echo '0:0: execution error: A privilege violation occurred. (-10004)' >&2; exit 1 ;;
          esac
        done
        exec /usr/bin/osascript "$@"
        """

    static func fakeOpenspot(in folder: URL) -> String {
        """
        case "$1 $2" in
          'clipboard copy') cat > '\(folder.path)/clipboard' ;;
          'clipboard read') cat '\(folder.path)/clipboard' 2>/dev/null ;;
          'clipboard paste') if [ "$3" = --text ]; then printf '%s' "$4" > '\(folder.path)/pasted'; else cp '\(folder.path)/clipboard' '\(folder.path)/pasted'; fi ;;
          'setting get') cat "\(folder.path)/setting-$3" 2>/dev/null ;;
          'setting set') if [ $# -ge 4 ]; then printf '%s' "$4" > "\(folder.path)/setting-$3"; else rm -f "\(folder.path)/setting-$3"; fi ;;
          'folder pick') cat '\(folder.path)/picked' 2>/dev/null ;;
          'notify '*) shift; printf '%s\\n' "$*" >> '\(folder.path)/toasts' ;;
          'select '*) printf '%s\\n' "$2" >> '\(folder.path)/selected' ;;
          'route '*) printf '%s\\n' "$*" >> '\(folder.path)/routes' ;;
          'apps quit') if [ -f '\(folder.path)/quit-fails' ]; then echo "Openspot cannot ask $3 to quit." >&2; exit 1; fi; printf '%s\\n' "$3" >> '\(folder.path)/quit' ;;
          'run apps.list') mkdir -p '\(folder.path)/apps-data'; OPENSPOT_DATA='\(folder.path)/apps-data' sh '\(Repo.spot("apps").appendingPathComponent("apps.sh").path)' list < /dev/null | sed -n 's/^apps=//p' ;;
          'spot open') printf '%s\\n' "$3" >> '\(folder.path)/opened-spots' ;;
          'browser open') echo "$3" > '\(folder.path)/opened' ;;
          'open '*) shift; printf '%s\\n' "$*" > '\(folder.path)/file-open'; [ "$1" = --reveal ] && shift; echo "$1" > '\(folder.path)/opened' ;;
          'file open') shift 2; printf '%s\\n' "$*" > '\(folder.path)/file-open'; [ "$1" = --reveal ] && shift; echo "$1" > '\(folder.path)/opened' ;;
          'file read') case "$3" in /*) at=$3 ;; *) at=$OPENSPOT_DATA/$3 ;; esac; cat "$at" 2>/dev/null || { echo "Openspot cannot find $3." >&2; exit 1; } ;;
          'file write') [ ! -f '\(folder.path)/write-fails' ] || { echo 'broken' >&2; exit 1; }; mkdir -p "$OPENSPOT_DATA"; cat > "$OPENSPOT_DATA/$3.$$" && mv "$OPENSPOT_DATA/$3.$$" "$OPENSPOT_DATA/$3" ;;
          'timeline list') cat '\(folder.path)/timeline' 2>/dev/null ;;
          'timeline add') printf '%s\\n' "$3" >> '\(folder.path)/timeline-added'; echo added ;;
          'timeline forget') printf '%s\\n' "$3" >> '\(folder.path)/forgotten' ;;
          'link read')
            shift 2
            cached=
            [ "$1" = --cached ] && { cached=1; shift; }
            failed=0
            for url; do
              host=${url#*://}
              host=${host%%/*}
              if [ -z "$cached" ]; then
                printf '%s\\n' "$url" >> '\(folder.path)/fetched'
                [ -f '\(folder.path)/read-pause' ] && /bin/sleep 1
                case "$host" in
                  icons.test)
                    mkdir -p '\(folder.path)/link-cache'
                    echo 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==' | base64 -D > "\(folder.path)/link-cache/$host.png"
                    ;;
                  pages.test) title='Home | Pages' site=Pages description='Keeps every page you write' ;;
                  private.test) title='Sign in to Private' site=Private description='Enter your password' ;;
                  slow.test) echo $$ > '\(folder.path)/read.pid'; exec /bin/sleep 600 ;;
                  unreachable.test) echo "Openspot cannot read $host: A server with the specified hostname could not be found." >&2; failed=1 ;;
                esac
              fi
              printf 'url=%s\\n' "$url"
              [ -n "$title" ] && printf 'title=%s\\nsite=%s\\ndescription=%s\\n' "$title" "$site" "$description"
              title=
              [ -f "\(folder.path)/link-cache/$host.png" ] && printf 'icon=%s\\n' "\(folder.path)/link-cache/$host.png"
              printf '\\n'
            done
            exit $failed
            ;;
        esac
        """
    }

    static func fakeGh(answer: String) -> String {
        """
        [ -f '\(answer)' ] && { cat '\(answer)'; exit 0; }
        cat <<'END'
        {"data":{
          "mine":{"nodes":[
            {"title":"Fix \\\\ \\"tray\\"","url":"https://github.test/a/1","repository":{"name":"a"},"commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"FAILURE"}}}]}},
            {"title":"Live mode","url":"https://github.test/a/2","repository":{"name":"a"},"commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"PENDING"}}}]}},
            {"title":"Docs","url":"https://github.test/a/3","repository":{"name":"a"},"commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"SUCCESS"}}}]}}
          ]},
          "asked":{"nodes":[
            {"title":"Live mode","url":"https://github.test/a/2","repository":{"name":"a"},"commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"PENDING"}}}]}},
            {"title":"Review me","url":"https://github.test/b/4","repository":{"name":"b"},"commits":{"nodes":[{"commit":{"statusCheckRollup":null}}]}}
          ]}
        }}
        END
        """
    }

    static func fakeCurl(log: String) -> String {
        """
        for a; do url=$a; done
        echo "$url" >> '\(log)'
        exit 22
        """
    }

    func keep(_ json: String, of id: String, in folder: URL) throws {
        let data = folder.appendingPathComponent("home/.config/openspot/data/\(id)")
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        try json.write(to: data.appendingPathComponent("\(id).json"), atomically: true, encoding: .utf8)
    }

    @MainActor
    static func runs(of spot: Spot) -> SpotRuns {
        let runs = SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers)
        _ = runs.run(for: spot)
        return runs
    }

    func savedLink(_ url: String, in links: Spot) async throws {
        try await links.perform("new", input: "input.title=Site\ninput.url=\(url)\n", timeout: 60)
    }

    @MainActor
    static func answer(of spot: Spot, _ handler: String, input: String) async throws -> Frame {
        Frame(known: try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: spot, handler, input: input, limit: 30))
    }

    func pushedForm(_ action: CommandAction, of spot: Spot, item: SpotItem?, input: String = "", in folder: URL) async throws -> (form: ItemForm, page: String) {
        try await spot.perform(action.callName, input: (item.map { "input.openspot.item=\($0.run)\n" } ?? "") + input, timeout: 60)
        let push = try XCTUnwrap(try read("routes", in: folder).split(separator: "\n").last.map(String.init))
        let end = try XCTUnwrap(push.range(of: " --title ", options: .backwards), push)
        XCTAssertTrue(push.hasPrefix("route push "), push)
        let page = String(push[push.index(push.startIndex, offsetBy: "route push ".count)..<end.lowerBound])
        let output = try await spot.items(page: page, timeout: 60)
        let form = try XCTUnwrap(ItemForm(output: output), page)
        return (form, page)
    }

    func action(_ id: String, of spot: Spot) async throws -> CommandAction {
        let actions = try await spot.items(timeout: 60).actions
        return try XCTUnwrap(actions.first { $0.id == id })
    }

    func toasts(in folder: URL) -> [String] {
        ((try? read("toasts", in: folder)) ?? "").split(separator: "\n").map(String.init)
    }

    func read(_ name: String, in folder: URL) throws -> String {
        try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
    }

    func fakeTranslate(in folder: URL, status: String? = nil) throws -> Spot {
        let reply = status.map { "printf 'status=\($0)\\nfrom=ru\\nto=en\\n'" } ?? #"""
        case "$text" in *[а-я]*) found=ru ;; *) found=en ;; esac
        [ "$from" = auto ] || found=$from
        written=$(printf %s "$text" | tr a-mo-z A-MO-Z | sed 's/\\/\\\\/g' | awk 'NR > 1 { printf "\\n" } { printf "%s", $0 }')
        printf 'text=%s\nfrom=%s\n' "$written" "$found"
        """#
        let script = """
        #!/bin/sh
        if [ "$1" = clipboard ] || [ "$1" = notify ]; then
          \(Self.fakeOpenspot(in: folder))
          exit 0
        fi
        if [ "$2" = languages ]; then
          printf 'preferred=en\\npreferred=ru\\n\\nitem=en\\ntitle=English\\n\\nitem=ru\\ntitle=Russian\\n'
          exit 0
        fi
        from=$4
        text=$(cat; printf x)
        text=${text%x}
        \(reply)

        """
        let tool = folder.appendingPathComponent("tools/openspot")
        try script.writeScript(to: tool)
        return try shipped("Translate")
    }

    func text(of id: String, in output: Frame) -> String? {
        output.parts.first { $0.id == id }?.value
    }

    @MainActor
    static func drive(_ spot: Spot, _ steps: [(handler: String, value: String?)]) async throws -> Frame {
        var last = try await spot.items(timeout: 60)
        var panel = try XCTUnwrap(SheetParts(output: last))
        for step in steps {
            if let value = step.value { panel.set(value, of: step.handler) }
            last = Frame(known: try await SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers).answer(of: spot, step.handler, input: Message(step.handler, inputs: panel.inputs).text, limit: 30))
            panel.take(last, answering: panel.generation)
        }
        return last
    }

    func fakeEmoji(in folder: URL) throws -> Spot {
        let script = """
        #!/bin/sh
        case "$1" in
          clipboard) \(Self.fakeOpenspot(in: folder)) ;;
          emoji) printf 'item=👍\\ntitle=thumbs up\\nicon=👍\\ntones=👍 👍🏻 👍🏼 👍🏽 👍🏾 👍🏿\\n\\n' ;;
          symbols) printf 'item=→\\ntitle=rightwards arrow\\ndetail=Rightwards Arrows\\nicon=→\\n' ;;
        esac

        """
        try script.writeScript(to: folder.appendingPathComponent("tools/openspot"))
        try "#!/bin/sh\ncat '\(folder.path)/languages' 2>/dev/null || printf '(\\n    \"en-US\"\\n)\\n'\n".writeScript(to: folder.appendingPathComponent("tools/defaults"))
        return try shipped("Emojis & Symbols")
    }

    @MainActor
    static func targetOptions(of spot: Spot, release: URL) async throws -> (first: Int, last: Int) {
        let runs = SpotRuns(environment: TestEnvironment.values, callers: TestEnvironment.callers)
        defer { runs.quit() }
        let run = runs.run(for: spot)
        let options: () -> Int = {
            guard case .menu(let options, _)? = run.panel?.parts.first(where: { $0.id == "target" })?.control else { return 0 }
            return options.count
        }
        runs.panelOpened()
        run.open {}
        try await wait("the parts") { run.panel != nil }
        let first = options()
        FileManager.default.createFile(atPath: release.path, contents: Data())
        try await wait("both languages") { options() >= 2 }
        return (first, options())
    }
}
