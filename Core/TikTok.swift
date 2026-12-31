enum TikTok {
    static func filter(_ name: String) -> SiteFilter {
    let paths = [
        "^/@\(name)(/video/[0-9]+)?/?$",
        #"^/(login|signup|passport|verify|messages|inbox|upload|tiktokstudio|creator-center|creator-tools|analytics|setting)(/.*)?$"#
    ]
    return SiteFilter(
        routes: ["www.tiktok.com": paths, "tiktok.com": paths, "m.tiktok.com": paths],
        denied: [#"^/$"#, #"^/(foryou|for-you|following|explore|discover|live|fyp|feed|friends)(/|$)"#,
                 #"^/[a-z]{2}(-[a-z]{2})?/?$"#],
        css: """
        a[href="/"], a[href*="/foryou"], a[href*="/explore"], a[href*="/following"],
        [data-e2e="recommend-list"], [data-e2e="recommend-item"],
        [data-e2e="nav-foryou"], [data-e2e="video-feed"], [data-e2e="related-video"],
        [data-e2e="browse-video-next"], [data-e2e="browse-video-prev"],
        [data-e2e="suggested-accounts"], [data-e2e="feed-video"]
        {display:none!important}
        """)
    }
}
