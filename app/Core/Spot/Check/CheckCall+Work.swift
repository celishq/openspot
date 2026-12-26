import Foundation

extension CheckCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .sheet:
            return { [stdin = context.stdin] in
                let faults = FrameCheck(text: await stdin.text()).sheetFaults
                let text = faults.map { $0 + "\n" }.joined() + (faults.isEmpty ? "No faults.\n" : "\(faults.count) faults.\n")
                return CommandAnswer(output: text, code: faults.isEmpty ? 0 : 1)
            }
        case .spot(let id):
            return { [places = context.places] in
                do {
                    let (check, folder) = try await KeptCheck.awaited(of: id, in: places)
                    return CommandAnswer(output: check.text(in: folder), code: check.faults.isEmpty ? 0 : 1)
                } catch {
                    return CommandAnswer(failure: error)
                }
            }
        case .folder(let path, let form):
            return { [places = context.places, place = context.folder, callers = context.runs?.callers, environment = context.runs?.environment ?? ProcessInfo.processInfo.environment] in
                let folder = path.map { SpotsFolder(url: URL(fileURLWithPath: $0, isDirectory: true, relativeTo: place).absoluteURL) } ?? places.spots
                let check = SpotCheck(folder: folder, callers: callers, environment: environment)
                let findings = await check.findings()
                let notes = ((try? check.notes()) ?? []).map { $0 + "\n" }.joined()
                return CommandAnswer(output: (try? form.text(of: findings)) ?? "", errors: notes, code: findings.isEmpty ? 0 : 1)
            }
        }
    }
}
