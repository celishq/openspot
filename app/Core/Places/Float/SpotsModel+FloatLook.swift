import CoreGraphics

extension SpotsModel {
    public func floatLook(of id: String) -> FloatLook? {
        guard let run = runsByID[id], run.panel?.isResizable == true else { return nil }
        let look = floatLooks[id] ?? FloatLook(size: run.spot.floatSize ?? SpotTokens.sheetRect(run.lines, parts: run.panel, top: .bare).size)
        return look.showsPeek && floatPeek(of: id) == nil ? look.togglingPeek() : look
    }

    public func floatPeek(of id: String) -> Peek? {
        runsByID[id]?.panel?.peekedField.flatMap(Peek.init(item:))
    }

    public func resizeFloat(_ id: String, to size: CGSize) {
        asOnePress {
            guard let look = floatLook(of: id), look.window != size else { return }
            keep(look.resized(to: size), of: id)
        }
    }

    @discardableResult
    public func toggleFloatPeek(_ id: String) -> Bool {
        asOnePress {
            guard let look = floatLook(of: id), floatPeek(of: id) != nil else { return false }
            keep(look.togglingPeek(), of: id)
            return true
        }
    }

    public func openInFloat(_ id: String) {
        asOnePress {
            float(id, isHung: false)
            host.dismiss()
        }
    }

    func readFloatLook(of id: String) {
        guard floatLooks[id] == nil, let look = files.floatLook(of: id) else { return }
        floatLooks[id] = look
    }

    private func keep(_ look: FloatLook, of id: String) {
        guard floatLooks[id] != look else { return }
        floatLooks[id] = look
        files.keep(look, of: id)
    }
}
