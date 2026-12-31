import SwiftUI
import Foundation

@MainActor final class Store: ObservableObject {
    @Published private(set) var state = LockState()
    @Published var now = Date()
    @Published var warning: String?
    @Published var page: Destination?
    @Published var instagram = UserDefaults.standard.string(forKey: "instagram") ?? ""
    @Published var tiktok = UserDefaults.standard.string(forKey: "tiktok") ?? ""
    @Published var webSeconds = 0
    private var lastSample: Date?
    private var lastDay = ""
    private var loaded = false
    private var file: URL { URL.applicationSupportDirectory.appending(path: "creator-state.json") }
    #if FULL
    let system = ScreenManager()
    #endif

    init() {
        do {
            try FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path) {
                state = try JSONDecoder().decode(LockState.self, from: Data(contentsOf: file))
            }
            loaded = true
        } catch { warning = "Настройки не читаются. Сохранение отключено, чтобы не потерять прежние правила." }
        tick(active: false)
    }
    var policy: Policy { state.active }
    var focused: Bool { policy.inFocus(at: now) }
    var strict: Bool { policy.strict || focused }
    func handle(_ site: Network) -> String {
        switch site {
        case .instagram: return instagram
        case .tiktok: return tiktok
        case .youtube: return ""
        }
    }
    func saveHandles(_ ig: String, _ tt: String) {
        guard ig.isEmpty || Network.instagram.validHandle(ig),
              tt.isEmpty || Network.tiktok.validHandle(tt) else {
            warning = "Введите ник без @ и ссылки. Используйте латинские буквы, цифры, точки и подчёркивания."
            return
        }
        instagram = ig
        tiktok = tt
        UserDefaults.standard.set(ig, forKey: "instagram")
        UserDefaults.standard.set(tt, forKey: "tiktok")
    }
    func tick(active: Bool) {
        now = Date()
        let key = "web." + String(Int(Calendar.current.startOfDay(for: now).timeIntervalSince1970))
        if lastDay != key {
            let prefs = UserDefaults.standard
            if let previous = prefs.string(forKey: "webDay"), previous != key {
                prefs.removeObject(forKey: previous)
            }
            prefs.set(key, forKey: "webDay")
            webSeconds = prefs.integer(forKey: key)
            lastDay = key
            lastSample = nil
        }
        if focused, page?.leisure == true {
            page = nil
            warning = "Начался период концентрации. Поиск и подписки снова откроются после него."
        }
        if active && page != nil {
            if let lastSample, now.timeIntervalSince(lastSample) >= 0.9 {
                webSeconds += min(2, Int(now.timeIntervalSince(lastSample).rounded()))
                UserDefaults.standard.set(webSeconds, forKey: key)
                self.lastSample = now
            } else if lastSample == nil { lastSample = now }
        } else { lastSample = nil }
    }
    func edit(_ mutate: (inout Policy) -> Void) {
        var next = policy
        mutate(&next)
        var draft = state
        var expanded = false
        #if FULL
        expanded = ScreenManager.expands(old: policy, new: next)
        #endif
        draft.change(next, now: Date(), selectionExpanded: expanded)
        persist(draft)
    }
    func cancel() {
        var draft = state
        draft.cancel()
        persist(draft)
    }
    func confirm() {
        var draft = state
        draft.confirm(at: Date())
        persist(draft)
    }
    private func persist(_ draft: LockState) {
        guard loaded else { warning = "Не удалось открыть локальные настройки."; return }
        do {
            let changed = draft.active != policy
            try JSONEncoder().encode(draft).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            state = draft
            if changed { sync() }
        } catch { warning = "Изменения не сохранены. Проверьте свободное место на iPhone." }
    }
    func sync() {
        #if FULL
        guard loaded else { return }
        system.apply(policy)
        #endif
    }
}

struct Destination: Identifiable {
    let id = UUID()
    let service: Network
    let title: String
    let icon: String
    let address: String
    var leisure = false
}

extension Network {
    var icon: String {
        switch self {
        case .instagram: return "camera"
        case .youtube: return "play.rectangle"
        case .tiktok: return "music.note"
        }
    }
    var hint: String {
        switch self {
        case .instagram: return "Без Reels и Explore"
        case .youtube: return "Без Shorts и рекомендаций"
        case .tiktok: return "Без ленты «Для вас»"
        }
    }
    func links(handle: String) -> [Destination] {
        func link(_ title: String, _ icon: String, _ address: String, _ leisure: Bool = false) -> Destination {
            Destination(service: self, title: title, icon: icon, address: address.isEmpty ? "" : "https://" + address, leisure: leisure)
        }
        switch self {
        case .instagram:
            return [
                link("Публикация", "square.and.arrow.up", "www.instagram.com/create/select/"),
                link("Профиль и комментарии", "person.crop.circle", handle.isEmpty ? "" : "www.instagram.com/\(handle)/"),
                link("Direct", "paperplane", "www.instagram.com/direct/inbox/"),
                link("Статистика", "chart.bar", "www.instagram.com/professional_dashboard/"),
                link("Войти", "person.badge.key", "www.instagram.com/accounts/login/")
            ]
        case .youtube:
            return [
                link("YouTube Studio", "slider.horizontal.3", "studio.youtube.com/"),
                link("Загрузить видео", "square.and.arrow.up", "www.youtube.com/upload"),
                link("Мой канал", "person.crop.circle", "www.youtube.com/channel_switcher"),
                link("Подписки", "rectangle.stack", "www.youtube.com/feed/subscriptions", true),
                link("Войти", "person.badge.key", "www.youtube.com/signin")
            ]
        case .tiktok:
            return [
                link("Загрузить видео", "square.and.arrow.up", "www.tiktok.com/tiktokstudio/upload"),
                link("Профиль и комментарии", "person.crop.circle", handle.isEmpty ? "" : "www.tiktok.com/@\(handle)"),
                link("Сообщения", "paperplane", "www.tiktok.com/messages"),
                link("TikTok Studio", "chart.bar", "www.tiktok.com/tiktokstudio"),
                link("Войти", "person.badge.key", "www.tiktok.com/login")
            ]
        }
    }
}
