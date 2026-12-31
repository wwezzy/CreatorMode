import SwiftUI
import WebKit

struct Browser: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var color = ColorSession()
    @State private var note: String?
    @State private var revision = 0
    @State private var domain = ""
    let page: Destination
    var body: some View {
        let visibleColor = phase == .active && color.enabled(at: store.now)
        VStack(spacing: 0) {
            HStack {
                Button("Закрыть") { dismiss() }
                Spacer()
                Text(domain.isEmpty ? page.service.rawValue : domain)
                    .font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Button { note = nil; revision += 1 } label: {
                    Image(systemName: "arrow.clockwise").frame(width: 44, height: 44)
                }.accessibilityLabel("Открыть исходную страницу")
            }.padding(.horizontal)
            if let note {
                HStack {
                    Text(note).font(.footnote)
                    Spacer()
                    Button("ОК") { self.note = nil }
                }.padding().background(.thinMaterial)
            }
            Divider()
            WebSurface(page: page, filter: page.service.filter(handle: store.handle(page.service), focus: store.focused),
                       strict: store.strict, inColor: visibleColor, note: $note, domain: $domain)
                .id("\(revision)-\(store.strict)-\(store.focused)")
                .saturation(visibleColor ? 1 : 0)
                .overlay { if phase != .active { Color(uiColor: .systemBackground) } }
            Divider()
            Button {
                if visibleColor { color.reset() }
                else if UIAccessibility.isGrayscaleEnabled {
                    note = "На iPhone включён системный фильтр. Временно выключите его через «Быстрые команды» универсального доступа."
                } else { color.enable(at: Date()) }
            } label: {
                if visibleColor, let until = color.until {
                    Label("Вернуть Ч/Б · \(max(0, Int(ceil(until.timeIntervalSince(store.now))))) с", systemImage: "circle.lefthalf.filled")
                } else {
                    Label("Цвет для фото и видео · 5 мин", systemImage: "photo.on.rectangle")
                }
            }.font(.subheadline.weight(.medium)).frame(minHeight: 48)
        }
        .onChange(of: phase) { _, value in if value != .active { color.reset() } }
        .onDisappear { color.reset() }
    }
}

private struct WebSurface: UIViewRepresentable {
    let page: Destination
    let filter: SiteFilter
    let strict: Bool
    let inColor: Bool
    @Binding var note: String?
    @Binding var domain: String
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = false
        config.mediaTypesRequiringUserActionForPlayback = .all
        config.websiteDataStore = .default()
        let controller = config.userContentController
        let delegate = context.coordinator
        do {
            guard let location = Bundle.main.url(forResource: "Guard", withExtension: "js")
            else { throw CocoaError(.fileNoSuchFile) }
            let template = try String(contentsOf: location, encoding: .utf8)
            let source = try filter.script(strict: strict, template: template)
            controller.add(delegate, name: "blocked")
            let gray = """
            (() => {
              const style = document.createElement('style');
              style.textContent = 'html:not([data-creator-color]){filter:grayscale(1)!important}';
              (document.head || document.documentElement).appendChild(style);
            })();
            """
            controller.addUserScript(WKUserScript(source: gray, injectionTime: .atDocumentEnd,
                                                  forMainFrameOnly: true, in: .defaultClient))
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        } catch {
            delegate.notice("Не удалось загрузить фильтр. Страница закрыта.")
            return WKWebView(frame: .zero, configuration: config)
        }
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = delegate
        web.allowsBackForwardNavigationGestures = true
        web.allowsLinkPreview = false
        if let url = URL(string: page.address), delegate.allowed(url) { web.load(URLRequest(url: url)) }
        else { delegate.block() }
        return web
    }
    func updateUIView(_ web: WKWebView, context: Context) {
        let coordinator = context.coordinator
        if coordinator.inColor != inColor {
            coordinator.inColor = inColor
            coordinator.render(web)
        }
    }
    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.stopLoading()
        web.pauseAllMediaPlayback(completionHandler: nil)
        web.navigationDelegate = nil
        web.configuration.userContentController.removeScriptMessageHandler(forName: "blocked")
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let parent: WebSurface
        var inColor: Bool
        init(_ parent: WebSurface) {
            self.parent = parent
            self.inColor = parent.inColor
        }
        func render(_ web: WKWebView) {
            let source = "document.documentElement.toggleAttribute('data-creator-color', \(inColor));"
            web.evaluateJavaScript(source, in: nil, in: .defaultClient, completionHandler: nil)
        }
        func notice(_ text: String) {
            Task { @MainActor in self.parent.note = text }
        }
        func block() { notice("Переход закрыт фильтром. Для входа или публикации сайт может требовать своё приложение или браузер.") }
        func allowed(_ url: URL) -> Bool { parent.filter.permits(url, strict: parent.strict) }
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.frameInfo.isMainFrame { block() }
        }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { decisionHandler(.cancel); return }
            if action.targetFrame?.isMainFrame == false {
                decisionHandler(parent.filter.permitsFrame(url, strict: parent.strict) ? .allow : .cancel)
                return
            }
            guard allowed(url) else { decisionHandler(.cancel); block(); return }
            if action.targetFrame == nil {
                decisionHandler(.cancel)
                if action.request.httpMethod == "GET" { webView.load(action.request) }
                else { block() }
                return
            }
            decisionHandler(.allow)
        }
        func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            guard response.isForMainFrame else {
                let valid = response.response.url.map { parent.filter.permitsFrame($0, strict: parent.strict) } ?? false
                decisionHandler(valid ? .allow : .cancel)
                return
            }
            guard let url = response.response.url, allowed(url), response.canShowMIMEType
            else { decisionHandler(.cancel); block(); return }
            decisionHandler(.allow)
        }
        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            parent.domain = webView.url?.host ?? ""
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            render(webView)
            if let url = webView.url, !allowed(url) { webView.isHidden = true; block() }
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled {
                notice("Сайт не открылся. Проверьте соединение или повторите вход через официальный сайт.")
            }
        }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            notice("WebKit остановил страницу. Откройте её заново кнопкой обновления.")
        }
    }
}
