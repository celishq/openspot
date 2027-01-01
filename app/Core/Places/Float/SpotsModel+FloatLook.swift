import CoreGraphics

extension SpotsModel {
    public func floatWindow(of id: String) -> CGSize {
        let size = floatSize(of: id)
        return CGSize(width: size.width + peekWidth(ofFloat: id), height: size.height)
    }

    public func smallestFloat(of id: String) -> CGSize? {
        guard runsByID[id]?.resizesInFloat == true else { return nil }
        return CGSize(width: SpotTokens.floatMinSize.width + peekWidth(ofFloat: id), height: SpotTokens.floatMinSize.height)
    }

    public func isPinned(float id: String) -> Bool {
        floatLooks[id]?.isPinned == true
    }

    public func togglePin(ofFloat id: String) {
        asOnePress { change(floatLookOf: id) { $0.isPinned.toggle() } }
    }

    public func floatPeek(of id: String) -> Peek? {
        floatLooks[id]?.showsPeek == true ? peek(of: id, in: .float) : nil
    }

    public func resizeFloat(_ id: String, to window: CGSize) {
        asOnePress {
            guard smallestFloat(of: id) != nil, window != floatWindow(of: id) else { return }
            change(floatLookOf: id) { $0.size = CGSize(width: window.width - peekWidth(ofFloat: id), height: window.height) }
        }
    }

    public func openInFloat(_ id: String) -> Bool {
        asOnePress {
            guard card(id: id)?.spot.floats == true else { return false }
            if !runs.floating.contains(id) { float(id, fromMenuBar: false) } else { _ = host.raise(id) }
            if isShown { host.dismiss(returnsFocus: false) }
            return true
        }
    }

    public func stage(_ scene: FloatScene) -> Bool {
        asOnePress {
            floatLooks[scene.spot] = FloatLook(size: scene.size, showsPeek: scene.showsPeek)
            return openInFloat(scene.spot)
        }
    }

    public func isStaged(_ scene: FloatScene) -> Bool {
        guard let run = runsByID[scene.spot], run.panel != nil else { return false }
        return !scene.showsPeek || floatPeek(of: scene.spot) != nil
    }

    func readFloatLook(of id: String) {
        guard floatLooks[id] == nil, let look = files.floatLook(of: id) else { return }
        floatLooks[id] = look
    }

    func change(floatLookOf id: String, _ body: (inout FloatLook) -> Void) {
        var look = floatLooks[id] ?? FloatLook()
        body(&look)
        guard floatLooks[id] != look else { return }
        floatLooks[id] = look
        files.keep(look, of: id)
    }

    private func peekWidth(ofFloat id: String) -> CGFloat {
        floatPeek(of: id) == nil ? 0 : SpotTokens.peekWidth
    }

    private func asked(by run: SpotRun, over sheet: CGSize) -> CGSize? {
        run.sheetWidth.map { CGSize(width: $0.points(in: host.floatRoom.width), height: run.list.columns == nil ? sheet.height : SpotTokens.sheetMaxHeight) }
    }

    private func table(of list: ItemList) -> CGSize? {
        let room = host.floatRoom.width
        let steps = [SpotTokens.tableFloatWidth] + SpotTokens.tableFloatCells.map(SpotTokens.width(columns:))
        return list.tableWidth(outOf: steps.filter { $0 < room } + [room]).map { CGSize(width: $0, height: SpotTokens.sheetMaxHeight) }
    }

    public func scrollTable(ofFloat id: String, by step: CGFloat) -> Bool {
        runsByID[id]?.tableScroll.move(by: step) == true
    }

    private func floatSize(of id: String) -> CGSize {
        guard let run = runsByID[id] else { return CGSize(width: SpotTokens.panelWidth, height: SpotTokens.cell) }
        let sheet = SpotTokens.sheetRect(run.lines, parts: run.panel, top: .bare).size
        guard run.resizesInFloat else { return sheet }
        let size = floatLooks[id]?.size ?? asked(by: run, over: sheet) ?? run.spot.floatSize ?? table(of: run.list) ?? sheet
        return CGSize(width: max(size.width, SpotTokens.floatMinSize.width), height: max(size.height, SpotTokens.floatMinSize.height))
    }
}

private extension SpotRun {
    var resizesInFloat: Bool {
        list.columns != nil || sheetWidth != nil || panel?.parts.contains(where: \.isMultiline) == true
    }
}
