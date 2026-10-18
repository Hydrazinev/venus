import XCTest
@testable import Venus

final class CoverHostPolicyTests: XCTestCase {
    private func allowed(_ s: String) -> Bool { CoverHostPolicy.isAllowed(URL(string: s)!) }

    func testGoogleAndYouTubePictureServersAreAllowed() {
        XCTAssertTrue(allowed("https://i.ytimg.com/vi/abc/hqdefault.jpg"))
        XCTAssertTrue(allowed("https://yt3.googleusercontent.com/x=w512-h512"))
        XCTAssertTrue(allowed("https://lh3.googleusercontent.com/x=w600-h600"))
        XCTAssertTrue(allowed("https://yt3.ggpht.com/x"))
        XCTAssertTrue(allowed("https://music.youtube.com/img.png"))
    }

    func testPlainHTTPIsRefused() {
        XCTAssertFalse(allowed("http://i.ytimg.com/vi/abc/hqdefault.jpg"))
    }

    func testLookAlikeHostsAreRefused() {
        XCTAssertFalse(allowed("https://ytimg.com.evil.example/x"))
        XCTAssertFalse(allowed("https://evil.example/ytimg.com"))
        XCTAssertFalse(allowed("https://notytimg.com/x"))
        XCTAssertFalse(allowed("https://googleusercontent.com.evil.example/x"))
    }

    func testOtherSchemesAreRefused() {
        XCTAssertFalse(allowed("file:///etc/passwd"))
        XCTAssertFalse(allowed("data:image/gif;base64,R0lGODlhAQABAAAAACw="))
        XCTAssertFalse(allowed("ftp://i.ytimg.com/x"))
    }

    func testOnlyAllowedURLsSurviveFiltering() {
        let urls = ["https://i.ytimg.com/a", "https://evil.example/b", "http://i.ytimg.com/c"].map { URL(string: $0)! }
        XCTAssertEqual(CoverHostPolicy.filter(urls).map(\.absoluteString), ["https://i.ytimg.com/a"])
    }
}

final class PageScriptScopeTests: XCTestCase {
    func testPageScriptsDoNothingOutsideYouTubeMusic() {
        for script in [PlayerScript.keepVisible, PlayerScript.stateObserver] {
            XCTAssertTrue(script.contains("location.hostname !== 'music.youtube.com'"))
        }
    }

    func testObserverNeverReadsPasswordOrFormFields() {
        let js = PlayerScript.stateObserver.lowercased()
        for word in ["password", "input", "cookie", "localstorage", "sessionstorage"] {
            XCTAssertFalse(js.contains(word), "observer mentions \(word)")
        }
    }
}
