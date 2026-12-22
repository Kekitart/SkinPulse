import XCTest
@testable import SkinPulse

final class UpdateCheckerTests: XCTestCase {
    func testEquivalentStableTagsCompareAsTheSameVersion() throws {
        let current = try XCTUnwrap(AppVersion("1.01"))
        let prefixed = try XCTUnwrap(AppVersion("v1.01"))
        let padded = try XCTUnwrap(AppVersion("1.01.0"))
        let zero = try XCTUnwrap(AppVersion("0"))
        let paddedZero = try XCTUnwrap(AppVersion("0.0.0"))
        XCTAssertEqual(current, prefixed)
        XCTAssertEqual(current, padded)
        XCTAssertEqual(zero, paddedZero)
        XCTAssertFalse(prefixed > current)
    }

    func testNewerStableReleaseIsDetected() throws {
        let current = try XCTUnwrap(AppVersion("1.01"))
        let newer = try XCTUnwrap(AppVersion("v1.02"))
        let suffix = try XCTUnwrap(AppVersion("v1.02-stable"))
        XCTAssertGreaterThan(newer, current)
        XCTAssertEqual(newer, suffix)
    }

    func testInvalidVersionsAreRejected() {
        for rawValue in ["", "v", "1..2", "1.2.x", "-1.0", "1.-2"] {
            XCTAssertNil(AppVersion(rawValue), "Unexpectedly parsed \(rawValue)")
        }
    }

    func testGitHubStableReleaseDecoding() throws {
        let data = Data("""
        {
          "tag_name": "v1.02",
          "name": "SkinPulse 1.02 Stable",
          "body": "Исправления виджета и графика.",
          "html_url": "https://github.com/Kekitart/SkinPulse/releases/tag/v1.02",
          "draft": false,
          "prerelease": false
        }
        """.utf8)
        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        XCTAssertEqual(release.tagName, "v1.02")
        XCTAssertEqual(release.name, "SkinPulse 1.02 Stable")
        XCTAssertEqual(release.htmlURL.absoluteString, "https://github.com/Kekitart/SkinPulse/releases/tag/v1.02")
        XCTAssertFalse(release.draft)
        XCTAssertFalse(release.prerelease)
    }
}
