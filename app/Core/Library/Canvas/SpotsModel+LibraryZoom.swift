import Foundation

extension SpotsModel {
    public func zoomCanvas(_ zoom: LibraryZoom) {
        asOnePress {
            guard isLibraryOpen, library.isPaneShown, zoom != library.keptColumns.zoom else { return }
            library.zoom(zoom)
            saveColumns()
        }
    }

    public func zoomCanvas(closer: Bool) {
        guard let zoom = LibraryZoom.step(from: library.scale, closer: closer) else { return }
        zoomCanvas(zoom)
    }

    func takeZoomKey(_ key: ActionKey) -> Bool {
        guard isLibraryOpen, library.isPaneShown, key.isCommand else { return false }
        switch key.name {
        case "=", "+": zoomCanvas(closer: true)
        case "-": zoomCanvas(closer: false)
        case "0": zoomCanvas(.fit)
        default: return false
        }
        return true
    }
}
