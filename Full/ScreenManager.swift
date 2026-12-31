import DeviceActivity
import FamilyControls
import ManagedSettings
import SwiftUI

@MainActor final class ScreenManager: ObservableObject {
    @Published var granted = false
    @Published var failure: String?
    private let center = DeviceActivityCenter()

    static func expands(old: Policy, new: Policy) -> Bool {
        guard let a = try? old.applications(), let b = try? new.applications() else { return false }
        return a.isSubset(of: b)
    }
    func authorize(_ policy: Policy) async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            apply(policy)
        } catch {
            granted = false
            failure = "Доступ не выдан. Проверьте разрешения в разделе «Экранное время» и подпись Full."
        }
    }
    func apply(_ policy: Policy) {
        granted = AuthorizationCenter.shared.authorizationStatus == .approved
        failure = nil
        guard granted else { return }
        do {
            let tokens = try policy.applications()
            let old = try? Shared.read()
            let existing = Set(center.activities)
            var required = Set<DeviceActivityName>()
            if !tokens.isEmpty {
                required.formUnion(policy.windows.map(Shared.focus))
                if policy.minutes != nil { required.insert(Shared.daily) }
            }
            // A successful registration is separate from the snapshot consumed by the monitor.
            let prefs = UserDefaults.standard
            let key = "installedDailyPolicy"
            let installed = prefs.data(forKey: key).flatMap { try? JSONDecoder().decode(Policy.self, from: $0) }
            let limitChanged = policy.minutes != installed?.minutes || installed?.selection != policy.selection
            if old != policy { try Shared.save(policy) }
            if policy.minutes == nil || (policy.minutes ?? 0) > (old?.minutes ?? Int.max) {
                if Shared.exhausted(at: Date()) { try Shared.mark(.distantPast) }
            }
            try Shared.enforce(policy)
            let obsolete = existing.subtracting(required)
            if !obsolete.isEmpty { center.stopMonitoring(Array(obsolete)) }
            if !required.contains(Shared.daily) { prefs.removeObject(forKey: key) }
            for window in policy.windows where !tokens.isEmpty && !existing.contains(Shared.focus(window)) {
                let schedule = DeviceActivitySchedule(
                    intervalStart: components(window.start), intervalEnd: components(window.end), repeats: true)
                try center.startMonitoring(Shared.focus(window), during: schedule)
            }
            if let minutes = policy.minutes, !tokens.isEmpty,
               limitChanged || !existing.contains(Shared.daily) {
                let schedule = DeviceActivitySchedule(intervalStart: DateComponents(hour: 0, minute: 0),
                    intervalEnd: DateComponents(hour: 23, minute: 59, second: 59), repeats: true)
                let threshold = DateComponents(hour: minutes / 60, minute: minutes % 60)
                let event: DeviceActivityEvent
                if #available(iOS 17.4, *) {
                    event = DeviceActivityEvent(applications: tokens, threshold: threshold, includesPastActivity: true)
                } else {
                    event = DeviceActivityEvent(applications: tokens, threshold: threshold)
                }
                try center.startMonitoring(Shared.daily, during: schedule, events: [Shared.reached: event])
                prefs.set(try JSONEncoder().encode(policy), forKey: key)
            }
        } catch {
            failure = "Часть правил могла не примениться. Проверьте App Group, разрешение и лимиты мониторинга. \(error.localizedDescription)"
        }
    }
    private func components(_ minute: Int) -> DateComponents {
        DateComponents(hour: minute / 60, minute: minute % 60)
    }
}

struct SystemControls: View {
    @EnvironmentObject var store: Store
    @ObservedObject var manager: ScreenManager
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    private var tokens: Set<ApplicationToken> { (try? store.policy.applications()) ?? [] }
    var body: some View {
        Section {
            if manager.granted {
                Label("Доступ разрешён", systemImage: "checkmark.shield")
                Button("Выбрать приложения · \(tokens.count)") {
                    if let data = store.policy.selection, let saved = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
                        draft = saved
                    } else { draft = FamilyActivitySelection() }
                    picking = true
                }
                .sheet(isPresented: $picking) {
                    NavigationStack {
                        FamilyActivityPicker(selection: $draft)
                            .navigationTitle("Приложения")
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { picking = false } }
                                ToolbarItem(placement: .confirmationAction) { Button("Готово") { save() } }
                            }
                    }
                }
                ForEach(Array(tokens), id: \.self) { token in Label(token) }
                if !tokens.isEmpty {
                    Toggle("Блокировать постоянно", isOn: Binding(get: { store.policy.alwaysShield },
                        set: { value in store.edit { $0.alwaysShield = value } })).tint(.gray)
                    Picker("Общий лимит в день", selection: Binding(get: { store.policy.minutes ?? 0 },
                        set: { value in store.edit { $0.minutes = value == 0 ? nil : value } })) {
                        Text("Без лимита").tag(0)
                        ForEach([5,10,15,20,30,45,60,90,120,180,240], id: \.self) { Text("\($0) мин").tag($0) }
                    }
                }
            } else {
                Button("Дать доступ к экранному времени") {
                    Task { await manager.authorize(store.policy) }
                }
            }
            if let failure = manager.failure {
                Text(failure).font(.footnote)
                Button("Повторить") { store.sync() }
            }
        } header: { Text("Системные ограничения") }
        footer: {
            Text("Выберите по отдельности Instagram, TikTok и YouTube. Периоды из «Правил» действуют на этот же список. Постоянная блокировка действует весь день независимо от лимита.")
        }
        if manager.granted && !tokens.isEmpty {
            Section("В выбранных приложениях сегодня") {
                DeviceActivityReport(.init("CreatorToday"), filter: reportFilter)
                    .frame(height: 115)
                    .id(Calendar.current.startOfDay(for: store.now))
            }
        }
    }
    private var reportFilter: DeviceActivityFilter {
        let calendar = Calendar.current
        let day = calendar.dateInterval(of: .day, for: store.now) ?? DateInterval(start: store.now, duration: 86400)
        return DeviceActivityFilter(segment: .daily(during: day), users: .all, devices: .init([.iPhone]), applications: tokens)
    }
    private func save() {
        picking = false
        guard draft.categoryTokens.isEmpty, draft.webDomainTokens.isEmpty, draft.applicationTokens.count <= 50 else {
            manager.failure = "Отметьте только отдельные приложения, не категории или сайты. До 50 приложений."
            return
        }
        guard tokens != draft.applicationTokens else { return }
        do {
            let encoded = try JSONEncoder().encode(draft)
            store.edit { $0.selection = encoded }
        } catch { manager.failure = "Не удалось сохранить выбор." }
    }
}
