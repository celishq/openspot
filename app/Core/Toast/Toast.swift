import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class Toast: Identifiable {
    public let id: ToastID
    public internal(set) var note: ToastNote
    public internal(set) var words: String
    public internal(set) var title: String
    public internal(set) var detail: String
    public internal(set) var icon: Icon?
    @ObservationIgnored public internal(set) var size = CGSize.zero
    @ObservationIgnored var press: (@MainActor @Sendable () -> Void)?
    @ObservationIgnored var fixKey: Shortcut?
    @ObservationIgnored private var sentence: String?

    public init(id: ToastID, note: ToastNote, adding sentence: String? = nil, icon: Icon? = nil) {
        self.id = id
        self.note = note
        self.sentence = sentence
        self.icon = icon
        (words, title, detail) = Self.lines(of: note, adding: sentence)
    }

    func take(_ note: ToastNote, adding sentence: String?, icon: Icon?) {
        let (words, title, detail) = Self.lines(of: note, adding: sentence)
        self.sentence = sentence
        if note != self.note { self.note = note }
        if words != self.words { self.words = words }
        if title != self.title { self.title = title }
        if detail != self.detail { self.detail = detail }
        if icon != self.icon { self.icon = icon }
    }

    public var copy: Toast {
        Toast(id: id, note: note, adding: sentence, icon: icon)
    }
}
