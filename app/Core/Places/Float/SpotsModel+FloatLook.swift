import CoreGraphics

extension SpotsModel {
    public func floatWindow(of id: String) -> CGSize {
        let size = floatSize(of: id)
        return CGSize(width: size.width + peekWidth(ofFloat: id), height: size.height)
    }

    public func smallestFloat(of id: String) -> CGSize? {
        guard runsByID[id]?.panel?.resizesInFloat == true else { return nil }
        return CGSize(width: SpotTokens.floatMinSize.width + peekWidth(ofFloat: id), height: SpotTokens.floatMinSize.height)
    }

    public func floatsInWindow(_ id: String, followsDrag: Bool) -> Bool {
        guard let entry = card(id: id), entry.kind.opensSheet, !followsDrag, !runs.isHung(id) else { return false }
        return !entry.spot.floatsAtTextCursor && id != runs.sheet(for: .access)
    }

    public func isPinned(float id: String) -> Bool {
        floatLooks[id]?.isPinned == true
    }

    public func togglePin(ofFloat id: String) {
        asOnePress { change(floatLookOf: id) { $0.isPinned.toggle() } }
    }

    public func floatPeek(of id: String) -> Peek? {
        floatLooks[id]?.showsPeek == true ? peekedItem(inFloat: id).flatMap(peek(of:)) : nil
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
            if !runs.floating.contains(id) { float(id, isHung: false) } else { _ = host.raise(id) }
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

    private func floatSize(of id: String) -> CGSize {
        guard let run = runsByID[id] else { return CGSize(width: SpotTokens.panelWidth, height: SpotTokens.cell) }
        let sheet = SpotTokens.sheetRect(run.lines, parts: run.panel, top: .bare).size
        guard run.panel?.resizesInFloat == true else { return sheet }
        let size = floatLooks[id]?.size ?? run.spot.floatSize ?? sheet
        return CGSize(width: max(size.width, SpotTokens.floatMinSize.width), height: max(size.height, SpotTokens.floatMinSize.height))
    }
}

private extension SheetParts {
    var resizesInFloat: Bool {
        parts.contains(where: \.isMultiline)
    }
}
