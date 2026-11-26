import Foundation

enum RepeatMode: String, Codable, CaseIterable, Sendable { case off, one, all }

struct PlaybackQueue: Codable, Equatable, Sendable {
    private(set) var tracks: [PlaybackTrack] = []
    private(set) var index = 0
    var repeatMode: RepeatMode = .off
    var shuffle = false
    private var priority: [UUID]?
    var current: PlaybackTrack? { tracks.indices.contains(index) ? tracks[index] : nil }
    var positionLabel:String { current == nil ? "No track selected" : "Track \(index+1) of \(tracks.count)" }
    mutating func remove(_ ids:Set<UUID>) {
        let selected = current?.id
        tracks.removeAll { ids.contains($0.id) }
        priority?.removeAll { ids.contains($0) }
        index = selected.flatMap { id in tracks.firstIndex { $0.id == id } } ?? min(index,max(0,tracks.count-1))
    }
    mutating func replace(_ items:[PlaybackTrack],starting id:UUID) {
        tracks = items
        index = items.firstIndex { $0.id == id } ?? 0
        priority = nil
    }

    mutating func insertNext(_ track: PlaybackTrack) {
        guard let current, current.id != track.id else { return }
        tracks.removeAll { $0.id == track.id }
        guard let currentIndex = tracks.firstIndex(where: { $0.id == current.id }) else { return }
        index = currentIndex
        tracks.insert(track, at: currentIndex + 1)
        var pinned = priority ?? []
        pinned.removeAll { $0 == track.id }
        pinned.insert(track.id, at: 0)
        priority = pinned
    }

    mutating func select(_ id: UUID) {
        guard let i = tracks.firstIndex(where: { $0.id == id }) else { return }
        index = i
        priority?.removeAll { $0 == id }
    }
    mutating func advance(automatic:Bool) -> Bool {
        guard !tracks.isEmpty else { return false }
        if automatic, repeatMode == .one { return true }
        if let id = priority?.first, tracks.contains(where: { $0.id == id }) {
            select(id)
            return true
        }
        if shuffle, tracks.count > 1 {
            let choices = tracks.indices.filter { $0 != index }
            if let next = choices.randomElement() { index = next }; return true
        }
        if index+1 < tracks.count { index += 1; return true }
        if repeatMode == .all { index = 0; return true }
        return false
    }
    mutating func previous() {
        if index > 0 { index -= 1 }
        else if repeatMode == .all { index = max(0, tracks.count - 1) }
        if let id = current?.id { priority?.removeAll { $0 == id } }
    }
}
