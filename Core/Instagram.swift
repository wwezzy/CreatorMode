enum Instagram {
    static func filter(_ name: String) -> SiteFilter {
    let paths = [
        #"^/accounts/(login|signup|password|onetap|edit|two_factor_authentication)(/.*)?$"#,
        #"^/(challenge|checkpoint|two_factor|auth_platform|direct|create|professional_dashboard|insights)(/.*)?$"#,
        #"^/p/[a-z0-9_-]+(/comments)?/?$"#,
        "^/\(name)/?$"
    ]
    return SiteFilter(
        routes: ["instagram.com": paths, "www.instagram.com": paths, "m.instagram.com": paths],
        denied: [#"^/$"#, #"(^|/)(reels?|explore|stories|tv|suggested|discover)(/|$)"#],
        css: """
        a[href="/"], a[href*="/reel/"], a[href*="/reels"], a[href*="/explore"],
        a[href*="/stories/"], [role="tab"]:has(a[href*="/reels"]),
        article:has(a[href*="/reel/"]), [data-testid="suggested-posts"],
        [aria-label="Suggested for you"], [aria-label="Рекомендации для вас"]
        {display:none!important}
        """)
    }
}
