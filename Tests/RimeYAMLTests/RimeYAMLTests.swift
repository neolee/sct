import XCTest
import Yams
@testable import RimeYAML

final class RimeYAMLTests: XCTestCase {
    func testHexColorsSurviveYAMLRoundTrip() throws {
        let source = """
        patch:
          preset_color_schemes/example/back_color: 0x8A252A2E
          preset_color_schemes/example/text_color: 0x0000ff
          preset_color_schemes/example/label_color: '0x008877'
          style:
            border_color: 0x00AbCd
            font_point: 16
            alpha: 0.8
            inline_preedit: true
        """
        let root = try XCTUnwrap(RimeYAML.load(source) as? [String: Any])
        let serialized = try Yams.dump(object: root, sortKeys: true)
        let output = try XCTUnwrap(RimeYAML.load(serialized) as? [String: Any])
        let patch = try XCTUnwrap(output["patch"] as? [String: Any])
        XCTAssertEqual(patch["preset_color_schemes/example/back_color"] as? String, "0x8A252A2E")
        XCTAssertEqual(patch["preset_color_schemes/example/text_color"] as? String, "0x0000ff")
        XCTAssertEqual(patch["preset_color_schemes/example/label_color"] as? String, "0x008877")
        let style = try XCTUnwrap(patch["style"] as? [String: Any])
        XCTAssertEqual(style["border_color"] as? String, "0x00AbCd")
        XCTAssertEqual(style["font_point"] as? Int, 16)
        XCTAssertEqual(style["alpha"] as? Double, 0.8)
        XCTAssertEqual(style["inline_preedit"] as? Bool, true)
        XCTAssertFalse(serialized.contains("2317691438"))
    }

    func testNonColorScalarsAreStillTyped() throws {
        let decoded = try XCTUnwrap(RimeYAML.load("count: 12\nhex_count: 0x2A\nflag: false\ntext: example") as? [String: Any])
        XCTAssertEqual(decoded["count"] as? Int, 12)
        XCTAssertEqual(decoded["hex_count"] as? Int, 42)
        XCTAssertEqual(decoded["flag"] as? Bool, false)
        XCTAssertEqual(decoded["text"] as? String, "example")
    }
}
