import XCTest
@testable import Venus

final class SignInLinkTests: XCTestCase {
    func testUsesTheLinkFoundOnThePage() {
        let found = "https://accounts.google.com/ServiceLogin?ltmpl=music&service=youtube&continue=https%3A%2F%2Fmusic.youtube.com%2F"
        XCTAssertEqual(SignInLink.resolve(found: found).absoluteString, found)
    }

    func testFallsBackWhenNothingWasFound() {
        XCTAssertEqual(SignInLink.resolve(found: nil), SignInLink.fallback)
        XCTAssertEqual(SignInLink.resolve(found: ""), SignInLink.fallback)
    }

    func testRefusesLinksThatAreNotGoogleSignIn() {
        XCTAssertEqual(SignInLink.resolve(found: "https://evil.example/ServiceLogin"), SignInLink.fallback)
        XCTAssertEqual(SignInLink.resolve(found: "https://accounts.google.com.evil.example/x"), SignInLink.fallback)
        XCTAssertEqual(SignInLink.resolve(found: "http://accounts.google.com/ServiceLogin"), SignInLink.fallback)
        XCTAssertEqual(SignInLink.resolve(found: "javascript:alert(1)"), SignInLink.fallback)
    }

    func testFallbackSignsInToYouTubeAndReturnsToYouTubeMusic() {
        let url = SignInLink.fallback
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "accounts.google.com")
        XCTAssertTrue(url.absoluteString.contains("service=youtube"))
        XCTAssertTrue(url.absoluteString.contains("music.youtube.com"))
    }
}
