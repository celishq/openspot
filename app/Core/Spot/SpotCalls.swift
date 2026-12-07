import Foundation

struct SpotCalls {
    let places: AppPlaces
    let folder: URL
    let app: (any RunningApp)?
    let runs: SpotRuns?
    let secrets: SecretStore
    let account: Account?
    let caller: Spot?
    let mac: Mac
    let access: KeptSystem
    let api: CommandAPI
    let spotCaller: SpotCaller?

    init(_ context: CallContext) {
        api = context.api
        spotCaller = context.request.caller
        mac = context.mac
        access = context.api.system
        caller = context.caller
        places = context.places
        folder = context.folder
        app = context.app
        runs = context.runs
        secrets = context.secrets
        account = context.account
    }

    func list(core: Bool, form: PrintForm) -> CommandAPI.Work {
        CommandAnswer.work { [api] in
            let list = await api.spotList()
            return try core ? list.core(form) : list.loaded(form)
        }
    }

    func add(_ source: String, isConfirmed: Bool, clash: SpotClash?) -> CommandAPI.Work {
        CommandAnswer.work { [places, folder, app] in
            guard StoreSource.namesOneSpot(source) else {
                let source = SpotSource(text: source, place: folder)
                let answer = try await places.lock.add(source, to: places.spots.url, isConfirmed: isConfirmed, naming: source.readFolderName())
                await app?.spotsChanged()
                return answer
            }
            let store = try await StoreSource.read(oneSpot: source, keptIn: places.config.keptStores, fetch: places.fetch)
            guard let id = store.spots().first?.id else { throw SpotError.failed(1, "\(source) holds no spot.") }
            let config = places.config.read()
            let catalog = SpotCatalog(places: places, config: config, stores: places.foundStores(in: config))
            guard let install = try catalog.install(id, in: places, from: store, command: "openspot spot add \(source)") else {
                return "\(id) is one of your spots already.\n"
            }
            let said = try await install.run(clash, isConfirmed: isConfirmed)
            await app?.spotsChanged()
            return said
        }
    }

    func restore(isConfirmed: Bool) -> CommandAPI.Work {
        { [places, app] in
            do {
                await places.refreshStores(now: RunClock().now())
                let answer = try await places.lock.restore(to: places.spots.url, isConfirmed: isConfirmed)
                await app?.spotsChanged()
                return answer
            } catch {
                return CommandAnswer(failure: error)
            }
        }
    }

    func remove(_ id: String) -> CommandAPI.Work {
        CommandAnswer.work { [places, app, secrets] in
            try Self.refuseCore(id, .delete, in: places)
            let removed = try places.lock.remove(id, from: places.spots.url).name
            try secrets.remove { SpotID($0).isSameFolder(as: SpotID(removed)) }
            await app?.spotsChanged()
            return "Removed \(removed).\n"
        }
    }

    func allow(_ word: String, for id: String) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            guard let use = try SpotUse.set([word], of: id).first else { return "" }
            guard !places.spots.isCore(id: id) else { throw SpotError.failed(1, SpotsFolder.unallowable(id)) }
            let answer = try await places.lock.allow(use, for: id)
            await app?.spotsChanged()
            return answer
        }
    }

    func open(_ id: String, query: String?) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("spot open \(id)") }
        return CommandAnswer.work { [runs, spotCaller] in
            if let spotCaller, await spotCaller.install == .keep { return "" }
            if let spotCaller, await !spotCaller.mayOpen { throw Self.unopened(by: spotCaller) }
            if await runs?.sheets[id]?.spot.isDraft == true {
                throw SpotError.failed(1, "`\(id)` is a draft. Remove `state` from its spot.toml when it works, or run `openspot render spot \(id) <file.png>` to see it.")
            }
            guard await app.open(FlowSheet(spot: id, query: query)) else { throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.") }
            await spotCaller?.markPage()
            return ""
        }
    }

    func choose(for id: String) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("spot choose \(id)") }
        return CommandAnswer.work { [spotCaller] in
            if let spotCaller, await !spotCaller.mayOpen { throw Self.unopened(by: spotCaller) }
            guard await app.choose(for: id) else { throw SpotError.failed(1, "Openspot has no spot `\(id)` that takes files. Add drop to its spot.toml.") }
            return ""
        }
    }

    func act(_ act: CardAct, _ id: String) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("spot \(act.rawValue) \(id)") }
        return CommandAnswer.work { [places] in
            try Self.refuseCore(id, act, in: places)
            guard await app.act(act, on: id) else { throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.") }
            return ""
        }
    }

    private static func unopened(by caller: SpotCaller) -> SpotError {
        SpotError.failed(1, "\(caller.spot.name) opens a sheet only in a run that a person started. Send a notification instead.")
    }

    private static func refuseCore(_ id: String, _ act: CardAct, in places: AppPlaces) throws {
        guard [.edit, .prompt, .delete].contains(act), places.spots.isCore(id: id) else { return }
        throw SpotError.failed(1, act == .delete ? SpotsFolder.unremovable(id) : SpotsFolder.uneditable(id))
    }

    func arrange() -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("panel edit") }
        return CommandAnswer.work {
            await app.arrange()
            return ""
        }
    }

    func show(_ id: String) -> CommandAPI.Work? {
        guard let app else { return nil }
        return CommandAnswer.work {
            guard await app.reveal(id) else { throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot check spots` to see each file that does not load.") }
            return "Openspot shows \(id).\n"
        }
    }

    func run(_ id: String, _ arguments: [String], isDryRun: Bool, input: (@Sendable () async -> String)?, output: CommandOutput) -> CommandAPI.Work {
        { [places, folder, runs, caller] in
            let spots = places.spots
            let id = caller.map { places.lock.meant(id, by: $0.id) } ?? id
            let found: Spot?
            do {
                found = try spots.scan().allowing((try? places.lock.entries()) ?? []).scripts.first { $0.id == id }
            } catch {
                return CommandAnswer(errors: "\((error as? SpotError)?.reason ?? error.localizedDescription)\n", code: 1)
            }
            guard let spot = found else {
                return CommandAnswer(errors: "Openspot has no spot \(id) in \(spots.url.path). Run `openspot check spots` to see each file that does not load.\n", code: 1)
            }
            let handler: (name: String?, inputs: [TextBlock.Field])
            do {
                handler = try Self.handler(arguments, of: spot)
                if isDryRun, (try? handler.name.map(spot.action))??.dryRun != true {
                    throw SpotError.fault("\(handler.name ?? "The call") of \(spot.name) has no dry-run. Only an action with dry-run = true in spot.toml runs with --dry-run.")
                }
            } catch {
                return CommandAnswer(errors: SpotRuns.reason(error) + "\n", code: 2)
            }
            let text = await input?()
            let usage = caller == nil || spot.reachesAccountKey ? nil : runs?.usage
            var chosen: [String: [String: String]] = [:]
            for setting in places.config.read().settings where setting.spot == spot.id { chosen[spot.id, default: [:]][setting.key] = setting.value }
            let settings = FieldValues(of: spot, in: chosen, secrets: places.secrets.values(of: spot.id)).settings
            let run = TerminalRun(
                spot: spot, handler: handler.name, input: text, inputs: handler.inputs, settings: settings, chosen: chosen,
                callers: runs?.callers, environment: places.environment, folder: folder, usage: usage, isDryRun: isDryRun
            )
            let begin = Date()
            var first = true
            let end = await run.start { frame in
                output.print((first ? "" : "---\n") + frame)
                first = false
            }
            if let usage, let caller {
                let failure: StatsLog.Failure? = switch end.code {
                case 0: nil
                case 124: .timeout
                default: .exit
                }
                usage.ran(spot, by: caller.id, CallOutcome(seconds: Date().timeIntervalSince(begin), failure: failure), at: usage.now())
            }
            return CommandAnswer(errors: end.errors, code: end.code)
        }
    }

    private static func handler(_ arguments: [String], of spot: Spot) throws -> (name: String?, inputs: [TextBlock.Field]) {
        guard let name = arguments.first else { return (nil, []) }
        let given = try Manifest.InputCheck.fields(of: Array(arguments.dropFirst()), as: .input)
        guard let action = try? spot.action(name) else { return (name, given) }
        return (name, try action.check.checked(given))
    }

    func push(_ id: String, route: String?, title: String?, replace: Bool) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("spot push \(id)") }
        return CommandAnswer.work { [spotCaller] in
            guard await app.push(id, route: route, title: title, replace: replace) else {
                throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.")
            }
            await spotCaller?.markPage()
            return ""
        }
    }

    func pop(_ id: String, all: Bool) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("spot pop \(id)") }
        return CommandAnswer.work {
            guard await app.pop(id, all: all) else { throw SpotError.failed(1, "The panel shows no sheet of `\(id)` to go back from.") }
            return ""
        }
    }

    func review(_ id: String) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("spot review \(id)") }
        return CommandAnswer.work {
            guard await app.review(id) else { throw SpotError.failed(1, "`\(id)` is not a spot that comes with Openspot or a spot of a store. Run `openspot store list` to see each one.") }
            return ""
        }
    }

    func new(_ name: String, from starter: SpotStarter) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            let file = try starter.write(name: name, in: places.spots.url)
            await app?.spotsChanged()
            return "Wrote \(file.path). Its ID is \(file.deletingPathExtension().lastPathComponent).\n"
        }
    }

    func actions(_ id: String?) -> CommandAPI.Work {
        CommandAnswer.work { [places] in
            let spots = try places.spots.scan().scripts.filter { id == nil || $0.id == id }
            if let id, spots.isEmpty {
                throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot check spots` to see each file that does not load.")
            }
            return ManifestSchema.json(spots.map(CallShape.listing(of:)))
        }
    }

    func verify(_ path: String) -> CommandAPI.Work {
        CommandAnswer.work { [folder, places] in
            let expanded = (path as NSString).expandingTildeInPath
            let url = expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded) : folder.appendingPathComponent(expanded)
            do {
                return try SpotPackage(contentsOf: url).checkedProof(by: places.knownChains).lines.map { $0 + "\n" }.joined()
            } catch {
                throw SpotError.failed(1, "\(url.lastPathComponent) does not pass. \((error as? SpotError)?.reason ?? error.localizedDescription)")
            }
        }
    }

    func publish(_ id: String, to store: String) -> CommandAPI.Work {
        guard let account else { return CommandAnswer.notRunning("spot publish") }
        return CommandAnswer.work { [places, folder] in
            let place = { (path: String) -> URL in
                let expanded = (path as NSString).expandingTildeInPath
                return expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded, isDirectory: true) : folder.appendingPathComponent(expanded, isDirectory: true)
            }
            let spot = id.contains("/") ? place(id) : nil
            return try await Publication(places: places, account: account).publish(id, at: spot, to: place(store))
        }
    }

    func build(_ id: String) -> CommandAPI.Work {
        CommandAnswer.work { [places] in
            guard let build = places.spots.readBuilds().first(where: { $0.id == id }) else {
                throw SpotError.failed(1, "Openspot has no spot \(id) with a build. Name the command that makes its program in build of its spot.toml.")
            }
            guard build.isDue() else { return "\(build.name) is built already.\n" }
            try await build.run()
            return "Built \(build.name).\n"
        }
    }

    func log(_ id: String) -> CommandAPI.Work {
        CommandAnswer.work { [places] in
            let text = places.log.text(of: id)
            return text.isEmpty ? "Openspot has made no call to \(id) yet. Use it in the panel, then run this again.\n" : text
        }
    }

    func stats(days: Int, spot: String?, format: Stats.Form, byVersion: Bool) -> CommandAPI.Work {
        CommandAnswer.work { [places, runs] in
            let counts = await StatsLog.days(days, runs: runs, stats: places.stats)
            return try Stats(days: counts, spot: spot, byVersion: byVersion).text(format)
        }
    }
}
