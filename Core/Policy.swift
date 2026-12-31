import Foundation

struct FocusWindow: Codable, Equatable, Identifiable {
    var id = UUID()
    var start: Int
    var end: Int
    var duration: Int { (end - start + 1440) % 1440 }
    func contains(_ minute: Int) -> Bool {
        (minute - start + 1440) % 1440 < duration
    }
    var label: String {
        String(format: "%02d:%02d – %02d:%02d", start / 60, start % 60, end / 60, end % 60)
    }
}

struct Policy: Codable, Equatable {
    var strict = true
    var windows: [FocusWindow] = []
    var alwaysShield = false
    var minutes: Int? = nil
    // Opaque selection encoded by FamilyControls, only present in Full.
    var selection: Data? = nil

    func inFocus(at date: Date, calendar: Calendar = .current) -> Bool {
        let minute = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        return windows.contains { $0.contains(minute) }
    }
    func needsDelay(from old: Policy, selectionExpanded: Bool) -> Bool {
        if old.strict && !strict || old.alwaysShield && !alwaysShield { return true }
        if (minutes ?? Int.max) > (old.minutes ?? Int.max) { return true }
        if old.selection != nil && selection != old.selection && !selectionExpanded { return true }
        return (0..<1440).contains { m in
            old.windows.contains { $0.contains(m) } && !windows.contains { $0.contains(m) }
        }
    }
}

struct LockState: Codable, Equatable {
    struct Request: Codable, Equatable {
        let policy: Policy
        let deadline: Date
    }
    private(set) var active = Policy()
    private(set) var pending: Request?
    static let delay: TimeInterval = 24 * 60 * 60

    mutating func change(_ next: Policy, now: Date, selectionExpanded: Bool = false) {
        guard next != active, next != pending?.policy else { return }
        if next.needsDelay(from: active, selectionExpanded: selectionExpanded) {
            pending = Request(policy: next, deadline: now.addingTimeInterval(Self.delay))
        } else {
            active = next
            pending = nil
        }
    }
    mutating func cancel() { pending = nil }
    // Confirmation is explicit. Extensions always enforce the active snapshot.
    mutating func confirm(at date: Date) {
        guard let pending, date >= pending.deadline else { return }
        active = pending.policy
        self.pending = nil
    }
}

struct ColorSession: Equatable {
    private(set) var until: Date?
    mutating func enable(at date: Date) { until = date.addingTimeInterval(300) }
    mutating func reset() { until = nil }
    func enabled(at date: Date) -> Bool { until.map { date < $0 } ?? false }
}
