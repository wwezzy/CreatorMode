import SwiftUI
import WebKit

struct Preferences: View {
    @EnvironmentObject var store: Store
    @State private var start = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var end = Calendar.current.date(bySettingHour: 11, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var clear = false
    private func minute(_ d: Date) -> Int {
        Calendar.current.component(.hour, from: d) * 60 + Calendar.current.component(.minute, from: d)
    }
    var body: some View {
        Form {
            PendingChange()
            Section {
                Toggle("Строгий режим", isOn: Binding(get: { store.policy.strict }, set: { value in
                    store.edit { $0.strict = value }
                }))
                .tint(.gray)
            } footer: {
                Text("Незнакомые страницы закрыты в строгом режиме. Главные ленты и короткие видео фильтруются всегда. Усиление действует сразу. Для ослабления подождите 24 часа и подтвердите изменение.")
            }
            Section {
                ForEach(store.policy.windows) { window in
                    HStack {
                        Text(window.label).monospacedDigit()
                        Spacer()
                        Button("Убрать") { store.edit { $0.windows.removeAll { $0.id == window.id } } }
                    }
                }
                DatePicker("Начало", selection: $start, displayedComponents: .hourAndMinute)
                DatePicker("Конец", selection: $end, displayedComponents: .hourAndMinute)
                Button("Добавить период") {
                    let window = FocusWindow(start: minute(start), end: minute(end))
                    guard window.duration >= 15, window.duration <= 1425 else {
                        store.warning = "Выберите период от 15 минут до 23 ч 45 мин."
                        return
                    }
                    guard !store.policy.windows.contains(where: { $0.start == window.start && $0.end == window.end })
                    else { return }
                    store.edit { $0.windows.append(window) }
                }.disabled(store.policy.windows.count >= 4)
            } header: { Text("Концентрация каждый день") }
            footer: { Text("До четырёх периодов по местному времени, в том числе через полночь. Включается строгий фильтр, закрывается просмотр YouTube. В Full также блокируются выбранные приложения.") }
            Section("Оттенки серого") {
                Label("Веб-окна открываются в Ч/Б", systemImage: "circle.lefthalf.filled")
                Text("Для всего iPhone откройте Настройки → Универсальный доступ → Дисплей и размер текста → Светофильтры → Оттенки серого. В «Быстрых командах» универсального доступа выберите «Светофильтры» для тройного нажатия боковой кнопки.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                Button("Удалить данные сайтов") { clear = true }
                    .confirmationDialog("Завершить все веб-сеансы?", isPresented: $clear) {
                        Button("Выйти и удалить", role: .destructive) {
                            Task {
                                await WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
                            }
                        }
                    }
            } footer: {
                Text("Владелец iPhone может удалить приложение или отозвать доступ к экранному времени. Фильтры действуют в Creator Mode. Блокировка других приложений требует Full и системного разрешения.")
            }
        }.navigationTitle("Ограничения")
    }
}

struct PendingChange: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if let request = store.state.pending {
            Section {
                Text(summary(request.policy))
                Text(request.deadline.formatted(date: .abbreviated, time: .shortened))
                    .font(.headline.monospacedDigit())
                Button("Подтвердить изменение") { store.confirm() }
                    .disabled(store.now < request.deadline)
                Button("Отменить запрос") { store.cancel() }
            } header: { Text("Изменение с задержкой") }
            footer: { Text("До подтверждения действуют прежние правила. Новый запрос заменит предыдущий. Усиление отменит запрос.") }
        }
    }
    private func summary(_ next: Policy) -> String {
        let old = store.policy
        if next.strict != old.strict { return "Отключить строгий режим" }
        if next.selection != old.selection { return "Изменить список приложений" }
        if next.alwaysShield != old.alwaysShield { return "Убрать постоянную блокировку" }
        if next.minutes != old.minutes { return next.minutes.map { "Увеличить лимит до \($0) мин" } ?? "Убрать дневной лимит" }
        return "Убрать период " + (old.windows.first { !next.windows.contains($0) }?.label ?? "")
    }
}
