import Foundation

extension SpotCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app, folder, runs) = (context.places, context.app, context.folder, context.runs)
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
        case .build(let id):
            return CommandAnswer.work {
                guard let build = places.spots.readBuilds().first(where: { $0.id == id }) else {
                    throw SpotError.failed(1, "Openspot has no spot \(id) with a build. Name the command that makes its program in build of its spot.toml.")
                }
                guard build.isDue() else { return "\(build.name) is built already.\n" }
                try await build.run()
                return "Built \(build.name).\n"
            }
        case .test(let name):
            return CommandAnswer.work {
                let expanded = (name as NSString).expandingTildeInPath
                let place = name.contains("/") ? (expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded, isDirectory: true) : folder.appendingPathComponent(expanded, isDirectory: true)) : nil
                guard let spot = place ?? places.spots.readFolder(of: name) else {
                    throw SpotError.failed(1, "Openspot has no spot \(name). Run `openspot spot list` to see each one.")
                }
                return try await SpotTest(folder: spot).run()
            }
        case .actions(let id):
            return CommandAnswer.work {
                let spots = try places.spots.scan().scripts.filter { id == nil || $0.id == id }
                if let id, spots.isEmpty {
                    throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot check spots` to see each file that does not load.")
                }
                return ManifestSchema.json(spots.map(CallShape.listing(of:)))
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
            return CommandAnswer.work {
                guard StoreSource.namesOneSpot(source) else {
                    let source = SpotSource(text: source, place: folder)
                    let answer = try await places.lock.add(source, to: places.spots.url, isConfirmed: isConfirmed, naming: source.readFolderName())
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
                if await runs?.byID[id]?.spot.isDraft == true {
                    throw SpotError.failed(1, "`\(id)` is a draft. Remove `state` from its spot.toml when it works, or run `openspot render spot \(id) <file.png>` to see it.")
                }
                guard await app.open(FlowSheet(spot: id, query: query)) else { throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.") }
                await spotCaller?.markPage()
                return ""
            }
        case .push(let id, let route, let title, let replace):
            guard let app else { return CommandAnswer.notRunning("spot push \(id)") }
            return CommandAnswer.work {
                guard await app.push(id, route: route, title: title, replace: replace) else {
                    throw SpotError.failed(1, "Openspot has no spot `\(id)`. Run `openspot spot list` to see each one.")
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
                let expanded = (path as NSString).expandingTildeInPath
                let url = expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded) : folder.appendingPathComponent(expanded)
                do {
                    return try SpotPackage(contentsOf: url).checkedProof(by: places.knownChains).lines.map { $0 + "\n" }.joined()
                } catch {
                    throw SpotError.failed(1, "\(url.lastPathComponent) does not pass. \((error as? SpotError)?.reason ?? error.localizedDescription)")
                }
            }
        case .publish(let id, let store):
            guard let account = context.account else { return CommandAnswer.notRunning("spot publish") }
            return CommandAnswer.work {
                let place = { (path: String) -> URL in
                    let expanded = (path as NSString).expandingTildeInPath
                    return expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded, isDirectory: true) : folder.appendingPathComponent(expanded, isDirectory: true)
                }
                let spot = id.contains("/") ? place(id) : nil
                let publication = Publication(places: places, account: account)
                guard let store else { return try await publication.publish(id, at: spot, to: places.defaultStore(in: places.config.read())) }
                return try await publication.sign(id, at: spot, into: place(store))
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
}
