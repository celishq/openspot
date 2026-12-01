public struct FormFocus: Equatable, Sendable {
    public let stops: [FormStop]
    public private(set) var at: FormStop?

    init(form: ItemForm) {
        stops = form.fields.filter(\.isStop).map { .field($0.name) } + [.save]
        at = form.fields.first { $0.takesFocus }.map { .field($0.name) }
    }

    public func moved(by step: Int) -> FormStop? {
        guard let now = stops.firstIndex(where: { $0 == at }) else { return step > 0 ? stops.first : stops.last }
        return stops[min(max(now + step, 0), stops.count - 1)]
    }

    public func valid(_ stop: FormStop?) -> FormStop? {
        stop.flatMap { stops.contains($0) ? $0 : nil }
    }

    mutating func move(to stop: FormStop?) {
        at = valid(stop)
    }
}
