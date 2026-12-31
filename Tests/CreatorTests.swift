import Foundation
import XCTest
#if SWIFT_PACKAGE
@testable import CreatorCore
#endif

final class CreatorTests: XCTestCase {
    func testRoutes() throws {
        let cases: [(Network, String, Bool)] = [
            (.instagram,"www.instagram.com/direct/inbox/",true),
            (.instagram,"instagram.com/my.name/",true),
            (.instagram,"instagram.com/myXname/",false),
            (.instagram,"www.instagram.com/unknown/",false),
            (.instagram,"www.instagram.com/create/select/",true),
            (.instagram,"www.instagram.com/accounts/login/?next=/direct/",true),
            (.instagram,"www.instagram.com/reels/",false),
            (.instagram,"www.instagram.com/REEL/abc",false),
            (.instagram,"www.instagram.com/explore/tags/abc",false),
            (.youtube,"m.youtube.com/watch?v=a",true),
            (.youtube,"www.youtube.com/results?search_query=car",true),
            (.youtube,"www.youtube.com/feed/subscriptions",true),
            (.youtube,"studio.youtube.com/",true),
            (.youtube,"studio.youtube.com/channel/UC123/comments",true),
            (.youtube,"www.youtube.com/%73horts/12",false),
            (.youtube,"www.youtube.com/@abc/shorts",false),
            (.youtube,"m.youtube.com/shorts",false),
            (.youtube,"accounts.google.com/ServiceLogin",true),
            (.youtube,"accounts.google.com/unverified",false),
            (.tiktok,"www.tiktok.com/@my.name",true),
            (.tiktok,"www.tiktok.com/@other/video/111",false),
            (.tiktok,"www.tiktok.com/tiktokstudio/upload",true),
            (.tiktok,"m.tiktok.com/foryou",false),
            (.tiktok,"www.tiktok.com/",false)
        ]
        for (service, path, allowed) in cases {
            let url = try XCTUnwrap(URL(string: "https://" + path))
            XCTAssertEqual(service.filter(handle: "My.Name").permits(url, strict: true), allowed, path)
        }
    }
    func testNonStrictBoundaries() throws {
        let f = Network.youtube.filter()
        for path in ["https://www.youtube.com/","https://www.youtube.com/shorts/7",
                     "http://www.youtube.com/watch","https://www.youtube.com.example.org/watch",
                     "https://user@www.youtube.com/watch","https://www.youtube.com:80/watch",
                     "https://www.youtube.com/%2573horts/7","youtube://watch",
                     "https://www.youtube.com//shorts","https://accounts.google.com/other"] {
            XCTAssertFalse(f.permits(try XCTUnwrap(URL(string: path)), strict: false), path)
        }
        let url = try XCTUnwrap(URL(string: "https://www.youtube.com/new"))
        XCTAssertFalse(f.permits(url, strict: true))
        XCTAssertTrue(f.permits(url, strict: false))
    }
    func testDelayAndRelaunch() throws {
        let now = Date(timeIntervalSince1970: 100)
        var state = LockState()
        let relaxed = Policy(strict: false)
        state.change(relaxed, now: now)
        var restored = try JSONDecoder().decode(LockState.self, from: JSONEncoder().encode(state))
        restored.confirm(at: now.addingTimeInterval(86399))
        XCTAssertTrue(restored.active.strict)
        restored.confirm(at: now.addingTimeInterval(86400))
        XCTAssertFalse(restored.active.strict)
        restored.change(Policy(), now: now.addingTimeInterval(86401))
        XCTAssertTrue(restored.active.strict)
        XCTAssertNil(restored.pending)
    }
    func testSystemPolicies() {
        let t = Date()
        var s = LockState()
        var next = Policy(alwaysShield: true, minutes: 30, selection: Data([1]))
        s.change(next, now: t)
        next.minutes = 20
        s.change(next, now: t)
        XCTAssertEqual(s.active.minutes, 20)
        next.minutes = 90
        s.change(next, now: t)
        XCTAssertEqual(s.active.minutes, 20)
        s.cancel()
        next = s.active
        next.selection = Data([2])
        s.change(next, now: t)
        XCTAssertNotNil(s.pending)
        next.selection = Data([1,2])
        s.change(next, now: t, selectionExpanded: true)
        XCTAssertNil(s.pending)
        next.alwaysShield = false
        s.change(next, now: t)
        XCTAssertTrue(s.active.alwaysShield)
        XCTAssertNotNil(s.pending)
    }
    func testOvernightFocus() {
        let w = FocusWindow(start: 1380, end: 90)
        XCTAssertTrue(w.contains(1380))
        XCTAssertTrue(w.contains(0))
        XCTAssertFalse(w.contains(90))
        var s = LockState()
        s.change(Policy(windows: [w]), now: Date())
        s.change(Policy(), now: Date())
        XCTAssertNotNil(s.pending)
        s.cancel()
        XCTAssertEqual(s.active.windows,[w])
    }
    func testFocusAndFrames() throws {
        let filter = Network.youtube.filter(focus: true)
        for path in ["https://m.youtube.com/watch?v=3","https://www.youtube.com/results","https://www.youtube.com/feed/subscriptions"] {
            XCTAssertFalse(filter.permits(try XCTUnwrap(URL(string: path)), strict: true))
        }
        XCTAssertTrue(filter.permits(try XCTUnwrap(URL(string: "https://studio.youtube.com/")), strict: true))
        for path in ["https://evil.example/", "https://www.google.com/search", "https://www.youtube.com/shorts/abc"] {
            XCTAssertFalse(filter.permitsFrame(try XCTUnwrap(URL(string: path)), strict: true))
        }
        XCTAssertTrue(filter.permitsFrame(try XCTUnwrap(URL(string: "https://www.google.com/recaptcha/api2/anchor")), strict: true))
    }
    func testReplacementDoesNotInheritDeadline() {
        let now = Date()
        var state = LockState()
        state.change(Policy(minutes: 15), now: now)
        state.change(Policy(minutes: 45), now: now)
        state.change(Policy(minutes: 60), now: now.addingTimeInterval(300))
        state.confirm(at: now.addingTimeInterval(86400))
        XCTAssertEqual(state.active.minutes, 15)
        state.change(Policy(minutes: 10), now: now.addingTimeInterval(86401))
        XCTAssertEqual(state.active.minutes, 10)
        XCTAssertNil(state.pending)
    }
    func testColorExpires() {
        let t = Date()
        var color = ColorSession()
        color.enable(at: t)
        XCTAssertTrue(color.enabled(at: t.addingTimeInterval(299)))
        XCTAssertFalse(color.enabled(at: t.addingTimeInterval(300)))
        color.reset()
        XCTAssertFalse(color.enabled(at: t))
    }
}
