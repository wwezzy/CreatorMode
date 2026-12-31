enum YouTube {
    private static let paths = [
        #"^/(watch|results|playlist|signin|signin_popup|account|upload|channel_switcher|create_channel)/?$"#,
        #"^/feed/(subscriptions|history|you|playlists)/?$"#,
        #"^/(channel/[^/]+|user/[^/]+|@[^/]+)(/(videos|streams|playlists|community|posts|about))?/?$"#,
        #"^/(live|post|embed)/[a-z0-9_-]+/?$"#
    ]
    static let filter = SiteFilter(
        routes: [
            "www.youtube.com": paths, "youtube.com": paths, "m.youtube.com": paths,
            "studio.youtube.com": [#"^/$"#, #"^/(channel|video|playlist|upload|signin)(/.*)?$"#],
            "accounts.google.com": [#"^/(servicelogin|signin|v3|accountchooser|o|interactiveLogin|checkcookie|gsi|lifecycle|challenge)(/.*)?$"#.lowercased()]
        ],
        denied: [#"(^|/)shorts?(/|$)"#, #"^/feed/(trending|explore|popular)(/|$)"#],
        css: """
        a[href*="/shorts"], ytd-reel-shelf-renderer, ytm-reel-shelf-renderer,
        ytm-shorts-lockup-view-model, ytd-rich-item-renderer:has(a[href*="/shorts/"]),
        ytd-video-renderer:has(a[href*="/shorts/"]), ytm-video-with-context-renderer:has(a[href*="/shorts/"]),
        ytd-rich-section-renderer:has(ytd-reel-shelf-renderer),
        ytd-browse[page-subtype="home"], ytm-browse[tab-identifier="FEwhat_to_watch"],
        #related, ytd-watch-next-secondary-results-renderer, ytm-watch-next-secondary-results-renderer,
        ytm-item-section-renderer[section-identifier="related-items"], ytd-compact-video-renderer,
        .ytp-endscreen-content, .ytp-ce-element, .ytp-autonav-endscreen-upnext-container,
        a[href="/feed/trending"], a[href="/feed/explore"], a[href="/"]
        {display:none!important}
        """)
}
