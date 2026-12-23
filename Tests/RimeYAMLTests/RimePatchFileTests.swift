import Foundation
import XCTest
@testable import RimeYAML

final class RimePatchFileTests: XCTestCase {
    private func withPatch(_ contents: String?, test: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("squirrel.custom.yaml")
        if let contents { try contents.write(to: url, atomically: true, encoding: .utf8) }
        try test(url)
    }

    func testSettingRetainsExistingUserPatchAndRootFields() throws {
        try withPatch("""
        custom_version: "mine"
        patch:
          style:
            font_point: 12
            candidate_format: '[label]. [candidate] [comment]'
          key_binder/bindings:
            - {when: always, accept: F1, send: Page_Up}
          key_binder/bindings/+:
            - {when: always, accept: Control+slash, toggle: simplification}
          preset_color_schemes/my_theme/back_color: 0x8A252A2E
        """) { url in
            try RimePatchFile.edit(url) { patch in
                RimePatchFile.set(18, for: "style/font_point", in: &patch)
                return true
            }
            let root = try RimePatchFile.read(url)
            XCTAssertEqual(root["custom_version"] as? String, "mine")
            let patch = try XCTUnwrap(root["patch"] as? [String: Any])
            let style = try XCTUnwrap(patch["style"] as? [String: Any])
            XCTAssertEqual(style["font_point"] as? Int, 18)
            XCTAssertEqual(style["candidate_format"] as? String, "[label]. [candidate] [comment]")
            XCTAssertNil(patch["style/font_point"])
            XCTAssertNotNil(patch["key_binder/bindings"])
            let appended = try XCTUnwrap(patch["key_binder/bindings/+"] as? [[String: Any]])
            XCTAssertEqual(appended.first?["toggle"] as? String, "simplification")
            XCTAssertEqual(patch["preset_color_schemes/my_theme/back_color"] as? String, "0x8A252A2E")
        }
    }

    func testAppendingBindingsDoesNotReplaceAnExistingNestedList() throws {
        try withPatch("""
        patch:
          key_binder:
            bindings:
              - {when: always, accept: F1, send: Page_Up}
        """) { url in
            try RimePatchFile.edit(url) { patch in
                let bindings = [["when": "always", "accept": "Control+slash", "toggle": "simplification"]]
                RimePatchFile.set(bindings, for: "key_binder/bindings/+", in: &patch)
                return true
            }
            let patch = try XCTUnwrap(RimePatchFile.read(url)["patch"] as? [String: Any])
            let keyBinder = try XCTUnwrap(patch["key_binder"] as? [String: Any])
            let base = try XCTUnwrap(keyBinder["bindings"] as? [[String: Any]])
            XCTAssertEqual(base.first?["accept"] as? String, "F1")
            let added = try XCTUnwrap(patch["key_binder/bindings/+"] as? [[String: Any]])
            XCTAssertEqual(added.first?["toggle"] as? String, "simplification")
        }
    }

    func testResetReadsLatestDiskContents() throws {
        try withPatch("""
        patch:
          style:
            inline_preedit: false
            candidate_format: '[candidate]'
          third_party/custom_key: keep
        """) { url in
            // Simulate an external edit after the GUI read its cached values.
            try RimePatchFile.edit(url) { patch in
                RimePatchFile.set("new", for: "third_party/new_key", in: &patch)
                return true
            }
            try RimePatchFile.edit(url) { patch in
                RimePatchFile.remove("style/inline_preedit", from: &patch)
            }
            let patch = try XCTUnwrap(RimePatchFile.read(url)["patch"] as? [String: Any])
            let style = try XCTUnwrap(patch["style"] as? [String: Any])
            XCTAssertNil(style["inline_preedit"])
            XCTAssertEqual(style["candidate_format"] as? String, "[candidate]")
            XCTAssertEqual(patch["third_party/custom_key"] as? String, "keep")
            XCTAssertEqual(patch["third_party/new_key"] as? String, "new")
        }
    }

    func testMalformedOrUnexpectedExistingFileIsNeverOverwritten() throws {
        for invalid in ["patch: [unfinished", "- not-a-mapping", "patch: not-a-mapping", "patch: [1, 2]"] {
            try withPatch(invalid) { url in
                let before = try Data(contentsOf: url)
                XCTAssertThrowsError(try RimePatchFile.edit(url) { patch in
                    RimePatchFile.set(true, for: "style/inline_preedit", in: &patch)
                    return true
                })
                XCTAssertEqual(try Data(contentsOf: url), before)
            }
        }
    }

    func testMissingAndEmptyPatchAreAllowed() throws {
        for source in [nil, "patch:\n"] as [String?] {
            try withPatch(source) { url in
                try RimePatchFile.edit(url) { patch in
                    RimePatchFile.set(true, for: "style/inline_preedit", in: &patch)
                    return true
                }
                let patch = try XCTUnwrap(RimePatchFile.read(url)["patch"] as? [String: Any])
                XCTAssertEqual(patch["style/inline_preedit"] as? Bool, true)
            }
        }
    }
}
