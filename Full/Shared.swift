import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings

extension Policy {
    func applications() throws -> Set<ApplicationToken> {
        guard let selection else { return [] }
        return try JSONDecoder().decode(FamilyActivitySelection.self, from: selection).applicationTokens
    }
}

enum Shared {
    static let daily = DeviceActivityName("creator.daily")
    static let reached = DeviceActivityEvent.Name("creator.threshold")
    static func focus(_ window: FocusWindow) -> DeviceActivityName {
        DeviceActivityName("creator.focus." + window.id.uuidString)
    }
    static func url(_ name: String) throws -> URL {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "CreatorGroup") as? String,
              let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { throw CocoaError(.fileNoSuchFile) }
        return folder.appendingPathComponent(name + ".json")
    }
    static func read() throws -> Policy {
        try JSONDecoder().decode(Policy.self, from: Data(contentsOf: url("policy")))
    }
    static func save(_ policy: Policy) throws {
        try JSONEncoder().encode(policy).write(to: url("policy"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    static func mark(_ date: Date) throws {
        try JSONEncoder().encode(date).write(to: url("threshold"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
    static func exhausted(at now: Date) -> Bool {
        guard let data = try? Data(contentsOf: url("threshold")),
              let date = try? JSONDecoder().decode(Date.self, from: data) else { return false }
        return Calendar.current.isDate(date, inSameDayAs: now)
    }
    static func enforce(_ policy: Policy, at now: Date = Date(), threshold: Bool = false) throws {
        let tokens = try policy.applications()
        let block = policy.alwaysShield || policy.inFocus(at: now) ||
            (policy.minutes != nil && (threshold || exhausted(at: now)))
        let settings = ManagedSettingsStore(named: .init("creator.rules"))
        settings.shield.applications = block && !tokens.isEmpty ? tokens : nil
    }
}
