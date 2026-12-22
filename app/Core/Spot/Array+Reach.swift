extension Array where Element: Equatable {
    func reaching(_ next: (Element) -> [Element]) -> [Element] {
        var found = self
        var place = 0
        while place < found.count {
            for element in next(found[place]) where !found.contains(element) { found.append(element) }
            place += 1
        }
        return Array(found.dropFirst(count))
    }
}
