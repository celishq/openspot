import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class Toast: Identifiable {
    public let id: ToastID
    public internal(set) var note: ToastNote
    public internal(set) var lines: ToastLines
    public internal(set) var mark: ToastMark
    @ObservationIgnored public internal(set) var size = CGSize.zero
    @ObservationIgnored var press: (@MainActor @Sendable () -> Void)?
    @ObservationIgnored var fixKey: Shortcut?
    @ObservationIgnored var settle: (@MainActor () -> Void)?
    @ObservationIgnored public internal(set) var lasts = Toasts.duration
    public internal(set) var left: TimeInterval?

    init(id: ToastID, note: ToastNote, lines: ToastLines, mark: ToastMark) {
        self.id = id
        self.note = note
        self.lines = lines
        self.mark = mark
    }

    func take(_ note: ToastNote, lines: ToastLines, mark: ToastMark) {
        if note != self.note { self.note = note }
        if lines != self.lines { self.lines = lines }
        if mark != self.mark { self.mark = mark }
    }

    public var copy: Toast {
        Toast(id: id, note: note, lines: lines, mark: mark)
    }
}
