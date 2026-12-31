import Foundation

enum Network: String, CaseIterable, Identifiable, Codable {
    case instagram = "Instagram", youtube = "YouTube", tiktok = "TikTok"
    var id: Self { self }
    func filter(handle: String = "", focus: Bool = false) -> SiteFilter {
        let name = validHandle(handle) ? handle.lowercased().replacingOccurrences(of: ".", with: "[.]") : "(?!)"
        switch self {
        case .instagram: return Instagram.filter(name)
        case .youtube:
            var filter = YouTube.filter
            if focus { filter.denied.append(#"^/(watch|results|feed|playlist|live|embed)(/|$)"#) }
            return filter
        case .tiktok: return TikTok.filter(name)
        }
    }
    func validHandle(_ input: String) -> Bool {
        let count = self == .tiktok ? 24 : 30
        return input.count <= count && input.range(of: #"^[a-zA-Z0-9_]+(?:\.[a-zA-Z0-9_]+)*$"#, options: .regularExpression) != nil
    }
}

struct SiteFilter: Codable {
    let routes: [String: [String]]
    var denied: [String]
    let css: String
    func permits(_ url: URL, strict: Bool) -> Bool {
        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, let host = url.host?.lowercased(),
              let allowed = routes[host] else { return false }
        let raw = url.path(percentEncoded: true)
        guard let decoded = raw.removingPercentEncoding,
              !decoded.contains("%"), !decoded.contains("\\"),
              !decoded.contains("//"), !decoded.contains("?"), !decoded.contains("#"),
              !decoded.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains),
              !decoded.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
        else { return false }
        let path = decoded.isEmpty ? "/" : decoded.lowercased()
        func matches(_ pattern: String) -> Bool {
            path.range(of: pattern, options: .regularExpression) != nil
        }
        if path == "/" && host != "studio.youtube.com" { return false }
        if denied.contains(where: matches) { return false }
        if !strict && host != "accounts.google.com" { return true }
        return allowed.contains(where: matches)
    }
    func permitsFrame(_ url: URL, strict: Bool) -> Bool {
        if ["about:blank","about:srcdoc"].contains(url.absoluteString) { return true }
        guard url.scheme == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, let host = url.host?.lowercased() else { return false }
        if routes[host] != nil { return permits(url, strict: strict) }
        let path = url.path.lowercased()
        switch host {
        case "www.google.com", "www.recaptcha.net", "recaptcha.google.com":
            return path.hasPrefix("/recaptcha/")
        case "newassets.hcaptcha.com", "challenges.cloudflare.com":
            return true
        default: return false
        }
    }
    func script(strict: Bool, template: String) throws -> String {
        let config = String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
        return template.replacingOccurrences(of: "__RULES__", with: config)
            .replacingOccurrences(of: "__STRICT__", with: strict ? "true" : "false")
    }
}
