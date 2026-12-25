import Foundation

extension SpotCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app, folder, runs, mac) = (context.places, context.app, context.folder, context.runs, context.mac)
        let spotCaller = context.request.caller
        switch self {
        case .new(let name, let starter):
            return CommandAnswer.work {
                let file = try starter.write(name: name, in: places.spots.url)
                await app?.spotsChanged()
                return "Wrote \(file.path). Its ID is \(file.deletingPathExtension().lastPathComponent).\n"
            }
        case .run(let id, let arguments, let isDryRun): return run(id, arguments, isDryRun: isDryRun, in: context)
        case .log(let id):
            return CommandAnswer.work {
                let text = places.log.text(of: id)
                return text.isEmpty ? "Openspot has made no call to \(id) yet. Use it in the panel, then run this again.\n" : text
            }
        case .build(let name):
            return CommandAnswer.work {
                let spot = name.contains("/") ? URL(typed: name, in: folder) : places.spots.readFolder(of: name)
                guard let build = spot.flatMap(SpotBuild.init(folder:)) else {
                    throw SpotError.failed(1, "Openspot has no spot \(name) with a build. Name the command that makes its program in build of its spot.toml.")
                }
                guard build.isDue() else { return "\(build.name) is built already.\n" }
                try await build.run()
                return "Built \(build.name).\n"
            }
        case .test(let name):
            return CommandAnswer.work {
                guard let spot = name.contains("/") ? URL(typed: name, in: folder) : places.spots.readFolder(of: name) else {
                    throw SpotError.failed(1, "Openspot has no spot \(name). Run `openspot spot list` to see each one.")
                }
                return try await SpotTest(folder: spot).run()
            }
        case .actions(let id):
            return CommandAnswer.work {
                let kept = places.config.read().actions
                let spots = try places.spots.scan().scripts.filter { id == nil || $0.id == id }.map { $0.taking(actions: kept) }
                if let id, spots.isEmpty {
                    throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot check spots` to see each file that does not load.")
                }
                let gists = (try? mac.readGuide())?.gists ?? .none
                return ManifestSchema.json(spots.map { CallShape.listing(of: $0, gists: gists) })
            }
        case .stats(let days, let spot, let format, let byVersion):
            return CommandAnswer.work {
                let counts = await StatsLog.days(days, runs: runs, stats: places.stats)
                return try Stats(days: counts, spot: spot, byVersion: byVersion).text(format)
            }
        case .show(let id):
            return app.map { app in
                CommandAnswer.work {
                    guard await app.reveal(id) else { throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot check spots` to see each file that does not load.") }
                    return "Openspot shows \(id).\n"
                }
            }
        case .list(let core, let form):
            return CommandAnswer.work { [api = context.api] in
                let list = await api.spotList()
                return try core ? list.core(form) : list.loaded(form)
            }
        case .add(let source?, let isConfirmed, let clash):
            if SetupFile.isFile(source) {
                return CommandAnswer.work { [theme = context.mac.theme] in
                    let setup = try await IncomingSetup.read(URL(typed: source, in: folder), in: places, themes: ThemeFolder(config: places.config, builtIn: theme))
                    guard isConfirmed else { throw SpotError.failed(1, setup.summary(asking: "openspot spot add \(source)\(clash.map { " --\($0.rawValue)" } ?? "")")) }
                    let said = try await setup.add(clash)
                    await app?.spotsChanged()
                    return said
                }
            }
            return CommandAnswer.work { [authorize = context.readAuthorization()] in
                guard StoreSource.namesOneSpot(source) else {
                    let source = SpotSource(text: source, place: folder)
                    let name = source.readFolderName()
                    let landing: SpotLanding = if clash == .replace, let name { .replace(name) } else { .add(name) }
                    let answer = try await places.lock.add(source, to: places.spots.url, isConfirmed: isConfirmed, landing: landing, authorize: authorize, discard: places.trash)
                    await app?.spotsChanged()
                    return answer
                }
                let store = try await StoreSource.read(import: source, keptIn: places.config.keptStores, fetch: places.fetch)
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
        case .browse(let server):
            return { [authorize = context.readAuthorization()] in await Self.browse(server, through: places.fetch, authorize: authorize) }
        case .add(nil, let isConfirmed, _):
            return {
                do {
                    await places.refreshStores(now: RunClock().now())
                    let answer = try await places.lock.restore(to: places.spots.url, isConfirmed: isConfirmed)
                    await app?.spotsChanged()
                    return answer
                } catch {
                    return CommandAnswer(failure: error)
                }
            }
        case .remove(let id):
            return CommandAnswer.work { [secrets = context.secrets] in
                try Self.refuseCore(id, .delete, in: places)
                let removed = try places.lock.remove(id, from: places.spots.url).name
                try secrets.remove { SpotID($0).isSameFolder(as: SpotID(removed)) }
                try SetupFolder(places: places).forget { SpotID($0).isSameFolder(as: SpotID(removed)) }
                await app?.spotsChanged()
                return "Removed \(removed).\n"
            }
        case .allow(let id, let use):
            return CommandAnswer.work {
                guard let use = try SpotUse.set([use], of: id).first else { return "" }
                guard !places.spots.runsFromCore(id: id) else { throw SpotError.failed(1, SpotsFolder.unallowable(id)) }
                let answer = try await places.lock.allow(use, for: id)
                await app?.spotsChanged()
                return answer
            }
        case .open(let id, let query):
            guard let app else { return CommandAnswer.notRunning("spot open \(id)") }
            return CommandAnswer.work {
                if let spotCaller, spotCaller.install == .keep { return "" }
                if let spotCaller, !spotCaller.mayOpen { throw Self.unopened(by: spotCaller) }
                guard await app.open(FlowSheet(spot: id, query: query)) else { throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.") }
                await spotCaller?.markPage()
                return ""
            }
        case .push(let id, let route, let title, let replace):
            guard let app else { return CommandAnswer.notRunning("spot push \(id)") }
            return CommandAnswer.work {
                guard await app.push(id, route: route, title: title, replace: replace) else {
                    let isUnasked = spotCaller.map { $0.request != nil && !$0.mayOpen } ?? false
                    guard !isUnasked, places.foundStores(in: places.config.read()).contains(where: { $0.find(id) != nil }) else {
                        throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.")
                    }
                    guard await app.openStore(id, search: nil) else { throw SpotError.failed(1, "Openspot did not open the Store.") }
                    return ""
                }
                await spotCaller?.markPage()
                return ""
            }
        case .pop(let id, let all):
            guard let app else { return CommandAnswer.notRunning("spot pop \(id)") }
            return CommandAnswer.work {
                guard await app.pop(id, all: all) else { throw SpotError.failed(1, "The panel shows no sheet of `\(id)` to go back from.") }
                return ""
            }
        case .choose(let id):
            guard let app else { return CommandAnswer.notRunning("spot choose \(id)") }
            return CommandAnswer.work {
                if let spotCaller, !spotCaller.mayOpen { throw Self.unopened(by: spotCaller) }
                guard await app.choose(for: id) else { throw SpotError.failed(1, "Openspot has no spot `\(id)` that takes files. Add drop to its spot.toml.") }
                return ""
            }
        case .act(let act, let id):
            guard let app else { return CommandAnswer.notRunning("spot \(act.rawValue) \(id)") }
            return CommandAnswer.work {
                try Self.refuseCore(id, act, in: places)
                guard await app.act(act, on: id) else { throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.") }
                return ""
            }
        case .review(let id):
            guard let app else { return CommandAnswer.notRunning("spot review \(id)") }
            return CommandAnswer.work {
                guard await app.review(id) else { throw SpotError.failed(1, "`\(id)` is not a spot that comes with Openspot or a spot of a store. Run `openspot store list` to see each one.") }
                return ""
            }
        case .verify(let path):
            return CommandAnswer.work {
                let url = URL(typed: path, in: folder)
                do {
                    return try SpotPackage(contentsOf: url).checkedProof(by: places.knownChains).lines.map { $0 + "\n" }.joined()
                } catch {
                    throw SpotError.failed(1, "\(url.lastPathComponent) does not pass. \((error as? SpotError)?.reason ?? error.localizedDescription)")
                }
            }
        case .publish(let id, let store):
            guard let account = context.account else { return CommandAnswer.notRunning("spot publish") }
            return CommandAnswer.work {
                let spot = id.contains("/") ? URL(typed: id, in: folder) : nil
                let publication = Publication(places: places, account: account)
                guard let store else { return try await publication.publish(id, at: spot, to: places.defaultStore(in: places.config.read())) }
                return try await publication.sign(id, at: spot, into: URL(typed: store, in: folder))
            }
        }
    }

    private static func unopened(by caller: SpotCaller) -> SpotError {
        SpotError.failed(1, "\(caller.spot.name) opens a sheet only in a run that a person started. Send a notification instead.")
    }

    private static func refuseCore(_ id: String, _ act: CardAct, in places: AppPlaces) throws {
        guard [.edit, .prompt, .delete].contains(act), places.spots.runsFromCore(id: id) else { return }
        throw SpotError.failed(1, act == .delete ? SpotsFolder.unremovable(id) : SpotsFolder.uneditable(id))
    }

    private static func handler(_ arguments: [String], of spot: Spot) throws -> (name: String?, inputs: [TextBlock.Field]) {
        guard let name = arguments.first else { return (nil, []) }
        let given = try Manifest.InputCheck.fields(of: Array(arguments.dropFirst()), as: .input)
        guard let action = try? spot.action(name) else { return (name, given) }
        return (name, try action.check.checked(given))
    }

    private func run(_ id: String, _ arguments: [String], isDryRun: Bool, in context: CallContext) -> CommandAPI.Work {
        let stdin = context.request.hasStdin ? context.stdin : nil
        return { [places = context.places, folder = context.folder, runs = context.runs, caller = context.caller, output = context.output] in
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
            let text = await stdin?.text()
            let usage = caller == nil || spot.reachesAccountKey ? nil : runs?.usage
            let chosen = CallContext.chosenSettings(of: spot.id, in: places)
            let settings = FieldValues(of: spot, in: chosen, secrets: places.secrets.values(of: spot.id)).settings
            let run = TerminalRun(
                spot: spot, handler: handler.name, input: text, inputs: handler.inputs, settings: settings, chosen: chosen,
                callers: runs?.callers, environment: places.environment, folder: folder, usage: usage, isDryRun: isDryRun,
                clock: runs?.clock ?? RunClock(), fetch: await runs?.fetch ?? Fetch(), account: context.account, runs: runs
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
                case 5: .timeout
                default: .exit
                }
                usage.ran(spot, by: caller.id, CallOutcome(seconds: Date().timeIntervalSince(begin), failure: failure), at: usage.now())
            }
            return CommandAnswer(errors: end.errors, code: end.code)
        }
    }
}
