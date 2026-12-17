extension SpotsModel {
    public func cornerMark(of entry: Entry) -> CornerMark? {
        if let failure = failure(of: entry) { return .failed(failure) }
        if entry.item == nil, waits(entry.spot.id) { return .locked }
        return isNew(entry) ? .new : nil
    }
}
