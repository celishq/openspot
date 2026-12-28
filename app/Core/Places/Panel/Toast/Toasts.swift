import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class Toasts {
    public static let limit = 20
    public static let duration: TimeInterval = 5
    static let longestSound: TimeInterval = 300
    private static let sample = ToastID(spot: "", name: .given("sound-sample"))
    public static let leeway = Duration.milliseconds(50)

    @ObservationIgnored public private(set) var queue: [Toast] = []
    public private(set) var front: Toast?
    public private(set) var isShown = false
    public private(set) var frontSize = CGSize.zero
    public private(set) var frontShift: CGFloat = 0
    public private(set) var count = 0
    public private(set) var leadKind: ToastKind?
    public private(set) var countdown: Countdown?
    @ObservationIgnored public weak var window: ToastWindow?
    @ObservationIgnored public weak var voice: ToastVoice?
    @ObservationIgnored private var sounding: [ToastID: Task<Void, Never>] = [:]
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private var lastMade = 0
    @ObservationIgnored private var ending: Task<Void, Never>?
    @ObservationIgnored private var hiding: Task<Void, Never>?
    public private(set) var isHovered = false
    @ObservationIgnored private var fixKeyToast: ToastID?

    public init(clock: RunClock = RunClock()) {
        self.clock = clock
    }

    public func add(_ note: ToastNote, spot: String = "", mark: ToastMark? = nil, press: (@MainActor @Sendable () -> Void)? = nil, fixKey key: Shortcut? = nil, lasts: TimeInterval = Toasts.duration, chime: Chime? = nil, settle: (@MainActor () -> Void)? = nil) {
        let id = ToastID(spot: spot, name: note.id.map(ToastID.Name.given) ?? .made(nextMade()))
        let existing = queue.first { $0.id == id }
        let isFront = existing == nil || front?.id == id
        let held = isFront ? key.flatMap { holdFixKey(id, key: $0) } : nil
        let sentence = held.flatMap { note.fix?.sentence(pressing: $0) }
        let lines = note.lines.adding(sentence)
        let mark = mark ?? ToastMark(of: note, from: nil)
        let toast = existing ?? Toast(id: id, note: note, lines: lines, mark: mark)
        existing?.take(note, lines: lines, mark: mark)
        toast.press = press
        toast.fixKey = key
        toast.settle = settle
        toast.lasts = lasts
        toast.size = window?.measure(toast) ?? .zero
        var settled: [@MainActor () -> Void] = []
        if existing == nil {
            queue.insert(toast, at: 0)
            settled = dropped(by: toast).compactMap(forget)
        }
        update()
        if let chime { play(chime, of: id) }
        settled.forEach { $0() }
        if existing != nil, front?.id == id { start(toast) }
    }

    public func drop(_ id: String, of spot: String) {
        leave(ToastID(spot: spot, name: .given(id)))
    }

    public func press(_ id: ToastID) {
        let toast = queue.first { $0.id == id }
        toast?.settle = nil
        toast?.press?()
        leave(id)
    }

    public func dismiss(_ id: ToastID) {
        leave(id)
    }

    func settleAll() {
        queue.filter { $0.settle != nil }.map(\.id).forEach(leave)
    }

    public func pause() {
        guard !isHovered else { return }
        isHovered = true
        ending?.cancel()
        ending = nil
        if let countdown { set(countdown.paused(at: clock.now())) }
    }

    public func resume() {
        guard isHovered else { return }
        isHovered = false
        guard let countdown, let front = queue.first else { return }
        run(countdown.resumed(at: clock.now()), of: front)
    }

    private func nextMade() -> Int {
        lastMade += 1
        return lastMade
    }

    private func dropped(by toast: Toast) -> [ToastID] {
        let giving = queue.filter { $0 !== toast && $0.id.spot == toast.id.spot && $0.note.kind == .work }.map(\.id)
        let staying = queue.filter { !giving.contains($0.id) }
        return giving + staying.dropFirst(Self.limit).map(\.id)
    }

    private func leave(_ id: ToastID) {
        guard queue.contains(where: { $0.id == id }) else { return }
        let settle = forget(id)
        update()
        settle?()
    }

    private func forget(_ id: ToastID) -> (@MainActor () -> Void)? {
        let settle = queue.first { $0.id == id }?.settle
        queue.removeAll { $0.id == id }
        silence(id)
        return settle
    }

    public func playSample(of sound: Sound) {
        voice?.stop(Self.sample)
        if sound != .silence { voice?.play(Chime(sound: sound), of: Self.sample) }
    }

    private func play(_ chime: Chime, of id: ToastID) {
        silence(id)
        voice?.play(chime, of: id)
        let due = clock.now().addingTimeInterval(Self.longestSound)
        sounding[id] = Task { [weak self, clock] in
            guard chime.repeats == .untilClicked else { return }
            do { try await clock.sleep(until: due, leeway: Self.leeway) } catch { return }
            guard !Task.isCancelled else { return }
            self?.silence(id)
        }
    }

    private func silence(_ id: ToastID) {
        guard let ending = sounding.removeValue(forKey: id) else { return }
        ending.cancel()
        voice?.stop(id)
    }

    private func update() {
        let next = queue.first
        if let next {
            hiding?.cancel()
            hiding = nil
            window?.reach(next.size.height)
            if isShown {
                window?.move { fit(next) }
                show(next)
            } else {
                show(next)
                fit(next)
                window?.bringToFront()
                window?.nextFrame { [weak self] in
                    guard let self, front === next, !isShown else { return }
                    isShown = true
                }
            }
        } else if isShown {
            isShown = false
            cut(to: nil)
            hiding = after(MotionTokens.fadeOut) { [weak self] in
                guard let self, queue.isEmpty else { return }
                front = nil
                set(nil)
                if isHovered { isHovered = false }
                window?.putAway()
            }
        }
        let kind = next?.note.kind
        if kind != leadKind { leadKind = kind }
        if queue.count != count { count = queue.count }
    }

    private func show(_ next: Toast) {
        guard next !== front else { return }
        front = next
        cut(to: next)
    }

    private func cut(to toast: Toast?) {
        ending?.cancel()
        ending = nil
        if let toast { start(toast) }
        if let toast, let key = toast.fixKey {
            if fixKeyToast != toast.id { holdFixKey(toast.id, key: key) }
        } else if fixKeyToast != nil {
            window?.dropFixKey()
            fixKeyToast = nil
        }
    }

    private func fit(_ next: Toast) {
        if next.size != frontSize { frontSize = next.size }
        let shift = window?.shift(for: next.size.width) ?? 0
        if shift != frontShift { frontShift = shift }
    }

    private func start(_ toast: Toast) {
        guard toast.note.kind != .work else { return set(nil) }
        if isHovered { return set(.paused(left: toast.lasts)) }
        run(.running(until: clock.now().addingTimeInterval(toast.lasts)), of: toast)
    }

    private func run(_ countdown: Countdown, of toast: Toast) {
        guard case .running(let due) = countdown else { return }
        let id = toast.id
        ending?.cancel()
        set(countdown)
        ending = Task { [weak self, clock] in
            do { try await clock.sleep(until: due, leeway: Self.leeway) } catch { return }
            guard !Task.isCancelled else { return }
            self?.leave(id)
        }
    }

    private func set(_ countdown: Countdown?) {
        if countdown != self.countdown { self.countdown = countdown }
    }

    @discardableResult
    private func after(_ seconds: TimeInterval, _ body: @escaping @MainActor () -> Void) -> Task<Void, Never> {
        Task { [clock] in
            do { try await clock.sleep(.seconds(seconds), .seconds(seconds) / 10) } catch { return }
            guard !Task.isCancelled else { return }
            body()
        }
    }

    @discardableResult
    private func holdFixKey(_ id: ToastID, key: Shortcut) -> Shortcut? {
        window?.dropFixKey()
        fixKeyToast = nil
        guard window?.holdFixKey(key, press: { [weak self] in self?.press(id) }) == true else { return nil }
        fixKeyToast = id
        return key
    }
}
