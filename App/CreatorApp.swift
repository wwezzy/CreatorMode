import SwiftUI

@main struct CreatorApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Color.primary)
                .task(id: phase) {
                    store.tick(active: phase == .active)
                    guard phase == .active else { return }
                    store.sync()
                    while !Task.isCancelled {
                        do { try await Task.sleep(for: .seconds(1)) } catch { break }
                        store.tick(active: true)
                    }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { Home(tab: $tab) }
                .tabItem { Label("Главная", systemImage: "house") }.tag(0)
            NavigationStack { Sites() }
                .tabItem { Label("Сети", systemImage: "square.grid.2x2") }.tag(1)
            NavigationStack { Studio() }
                .tabItem { Label("Создать", systemImage: "plus.square") }.tag(2)
            NavigationStack { Usage() }
                .tabItem { Label("Время", systemImage: "hourglass") }.tag(3)
            NavigationStack { Preferences() }
                .tabItem { Label("Правила", systemImage: "slider.horizontal.3") }.tag(4)
        }
        .fullScreenCover(item: $store.page) { page in Browser(page: page).environmentObject(store).tint(.primary) }
        .alert("Creator Mode", isPresented: Binding(get: { store.warning != nil }, set: { if !$0 { store.warning = nil } })) {
            Button("Понятно") { store.warning = nil }
        } message: { Text(store.warning ?? "") }
    }
}

struct Home: View {
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var scheme
    @Binding var tab: Int
    private var ink: Color { scheme == .dark ? .black : .white }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text(store.now, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "circle.lefthalf.filled")
                    Text("Ч/Б").font(.caption.bold())
                }
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        Label(store.focused ? "Концентрация" : store.strict ? "Строгий режим" : "Фильтр включён",
                              systemImage: "shield.lefthalf.filled").font(.subheadline.weight(.medium))
                        Spacer()
                        Image(systemName: "viewfinder").font(.title2)
                    }
                    Text("Что создадим\nсегодня?").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Button { tab = 2 } label: {
                        HStack {
                            Text("Открыть студию").fontWeight(.semibold)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                        }.padding().background(ink, in: Capsule()).foregroundStyle(scheme == .dark ? Color.white : Color.black)
                    }
                }.padding(22).foregroundStyle(ink)
                    .background(scheme == .dark ? Color.white : Color.black, in: RoundedRectangle(cornerRadius: 28))
                Text("Быстрый доступ").font(.title3.bold())
                ForEach(Network.allCases) { site in
                    NavigationLink { Studio(site: site) } label: {
                        HStack {
                            SiteRow(site: site)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.plain)
                    Divider()
                }
                if store.state.pending != nil {
                    Button("Проверить отложенное изменение") { tab = 4 }
                }
                Button { tab = 3 } label: {
                    HStack {
                        Label("В веб-окнах сегодня", systemImage: "clock")
                        Spacer()
                        Text("\(store.webSeconds / 60) мин").monospacedDigit()
                    }.font(.subheadline).foregroundStyle(.secondary)
                }
            }.padding(20)
        }.navigationTitle("Creator Mode")
    }
}

struct SiteRow: View {
    let site: Network
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: site.icon).font(.title2)
                .frame(width: 48, height: 48).background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 4) {
                Text(site.rawValue).font(.headline)
                Text(site.hint).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
        }.contentShape(Rectangle())
    }
}

struct Sites: View {
    var body: some View {
        List {
            Section {
                ForEach(Network.allCases) { site in
                    NavigationLink { Studio(site: site) } label: { SiteRow(site: site) }
                }
            } footer: { Text("Вход выполняется на сайте выбранной сети. Не вводите пароль, если адрес сайта вам незнаком.") }
            Handles()
        }.navigationTitle("Социальные сети")
    }
}

struct Handles: View {
    @EnvironmentObject var store: Store
    @State private var ig = ""
    @State private var tt = ""
    var body: some View {
        Section {
            TextField("Ник в Instagram", text: $ig)
            TextField("Ник в TikTok", text: $tt)
            Button("Сохранить") { store.saveHandles(ig, tt) }
                .disabled(ig == store.instagram && tt == store.tiktok)
        } header: { Text("Мои профили") }
        footer: { Text("Укажите ники без @. Они нужны для прямых ссылок и хранятся на iPhone. Владение профилем проверяет сам сайт.") }
        .textInputAutocapitalization(.never).autocorrectionDisabled()
        .onAppear { ig = store.instagram; tt = store.tiktok }
    }
}

struct Studio: View {
    @EnvironmentObject var store: Store
    @State var site: Network = .instagram
    @State private var query = ""
    var body: some View {
        List {
            Picker("Сеть", selection: $site) {
                ForEach(Network.allCases) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            Section {
                ForEach(site.links(handle: store.handle(site)), id: \.title) { item in
                    Button {
                        if item.address.isEmpty { store.warning = "Добавьте ник в разделе «Сети»." }
                        else { store.page = item }
                    } label: {
                        HStack {
                            Label(item.title, systemImage: item.icon)
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 6)
                    }.disabled(item.leisure && store.focused)
                }
            } header: { Text(site.hint) }
            footer: {
                Text("Доступ зависит от сайта, региона и типа аккаунта. Если вход, загрузка или аналитика недоступны в WebKit, приложение не может их включить.")
            }
            if site == .youtube {
                Section {
                    HStack {
                        TextField("Найти видео", text: $query).submitLabel(.search).onSubmit(search)
                        Button("Найти", action: search)
                    }.disabled(store.focused)
                } footer: {
                    Text(store.focused ? "Поиск и просмотр закрыты на время концентрации." : "Ответы на комментарии и статистика канала доступны в YouTube Studio, если сайт поддерживает вход.")
                }
            }
        }.navigationTitle("Студия")
    }
    private func search() {
        guard !store.focused, !query.trimmingCharacters(in: .whitespaces).isEmpty,
              var url = URLComponents(string: "https://www.youtube.com/results") else { return }
        url.queryItems = [URLQueryItem(name: "search_query", value: query)]
        if let address = url.string {
            store.page = Destination(service: .youtube, title: "Поиск", icon: "magnifyingglass", address: address, leisure: true)
        }
    }
}

struct Usage: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List {
            Section {
                Text("\(store.webSeconds / 60) мин \(store.webSeconds % 60) с")
                    .font(.largeTitle.bold()).monospacedDigit()
            } header: { Text("Веб-окна сегодня") }
            footer: { Text("Локальная оценка времени с открытой страницей, пока Creator Mode активен.") }
            #if FULL
            SystemControls(manager: store.system)
            #else
            Section("Версия Basic") {
                Label("Фильтрация внутри приложения", systemImage: "checkmark.shield")
                Text("Для системных отчётов, лимитов и блокировки оригинальных приложений нужна сборка Full с разрешением Apple.")
                    .foregroundStyle(.secondary)
            }
            #endif
            PendingChange()
        }.navigationTitle("Экранное время")
    }
}
