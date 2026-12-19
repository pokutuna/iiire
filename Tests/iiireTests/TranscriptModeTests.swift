import XCTest
@testable import iiire

/// 書き起こしのモードは worker の `ready` が伝えるモデルの情報から読み、モデルごとに保存した値を送る
final class TranscriptModeTests: XCTestCase {
    /// `speech worker haas-ja-v1.5` の `ready` の `model` から抜き出したもの
    private let haasInfo: [String: Any] = [
        "options": [
            ["name": "language", "type": "string", "default": "auto", "choices": ["auto", "ja"]],
            ["name": "transcript_mode", "type": "string", "default": "verbatim", "choices": ["verbatim", "intended"]],
        ],
    ]
    private var haas: TranscriptModes {
        TranscriptModes(model: "haas-ja-v1.5", choices: ["verbatim", "intended"], defaultMode: "verbatim")
    }

    func testParseReadsChoicesAndDefault() {
        XCTAssertEqual(TranscriptModes.parse(model: "haas-ja-v1.5", info: haasInfo), haas)
    }

    /// worker の起動フラグで既定のモードを変えていたら、それを既定として扱う
    func testParsePrefersWorkerDefaults() {
        let modes = TranscriptModes.parse(model: "haas-ja-v1.5", info: haasInfo, defaults: ["transcript_mode": "intended"])
        XCTAssertEqual(modes?.defaultMode, "intended")
        XCTAssertEqual(modes?.requested(saved: ["haas-ja-v1.5": "verbatim"]), "verbatim")
        XCTAssertEqual(TranscriptModes.parse(model: "haas-ja-v1.5", info: haasInfo, defaults: ["transcript_mode": "clean"]), haas)
    }

    func testModelWithoutModesHasNone() {
        let info: [String: Any] = ["options": [["name": "keywords", "type": "string"]]]
        XCTAssertNil(TranscriptModes.parse(model: "haas-ja-v1.0", info: info))
        XCTAssertNil(TranscriptModes.parse(model: "haas-ja-v1.0", info: nil))
    }

    /// 既定のモードは送らない。ほかのモデルの設定や、モデルが受け付けない名前も送らない
    func testRequestedModeIsTheSavedOneOfThisModel() {
        XCTAssertEqual(haas.requested(saved: ["haas-ja-v1.5": "intended"]), "intended")
        XCTAssertNil(haas.requested(saved: ["haas-ja-v1.5": "verbatim"]))
        XCTAssertNil(haas.requested(saved: ["cohere-transcribe-2.0": "clean"]))
        XCTAssertNil(haas.requested(saved: ["haas-ja-v1.5": "clean"]))
        XCTAssertEqual(haas.selected(saved: ["haas-ja-v1.5": "clean"]), "verbatim")
    }

    /// モデルごとに保存し、既定のモードに戻したら消す
    func testSettingKeepsOtherModels() {
        var json = SavedTranscriptModes.setting("intended", for: haas, in: #"{"cohere-transcribe-2.0":"clean"}"#)
        XCTAssertEqual(SavedTranscriptModes.decode(json), ["cohere-transcribe-2.0": "clean", "haas-ja-v1.5": "intended"])
        json = SavedTranscriptModes.setting("verbatim", for: haas, in: json)
        XCTAssertEqual(SavedTranscriptModes.decode(json), ["cohere-transcribe-2.0": "clean"])
        XCTAssertEqual(SavedTranscriptModes.decode("not json"), [:])
    }
}
