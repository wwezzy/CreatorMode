import DeviceActivity
import Foundation

final class ActivityMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        update()
    }
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        update()
    }
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        if activity == Shared.daily && event == Shared.reached { update(threshold: true) }
    }
    private func update(threshold: Bool = false) {
        guard let policy = try? Shared.read() else { return }
        let now = Date()
        if threshold && policy.minutes != nil { try? Shared.mark(now) }
        try? Shared.enforce(policy, at: now, threshold: threshold)
    }
}
