import Foundation

/// 読み込んだモデルが受け付ける書き起こしのモード (`transcript_mode`)。
/// モードの名前と意味はモデルごとに違う (Haas-ja-v1.5 は verbatim / intended、Cohere Transcribe は verbatim / clean)。
/// アプリでは名前を置き換えず、worker の `ready` が伝えるモデルの情報をそのまま使う。
struct TranscriptModes: Equatable {
    /// worker が読み込んだモデル
    let model: String
    let choices: [String]
    let defaultMode: String

    /// `ready` の `model` と `defaults` から読む。`transcript_mode` を受け付けないモデルなら nil。
    /// 既定のモードは、worker の起動フラグで決めたもの (`defaults`) をモデル自身の既定より優先する。
    /// どちらもリクエストで省いたときに worker が使うモードなので、送らずに済む
    static func parse(model: String, info: [String: Any]?, defaults: [String: Any]? = nil) -> TranscriptModes? {
        guard let options = info?["options"] as? [[String: Any]],
              let option = options.first(where: { $0["name"] as? String == "transcript_mode" }),
              let choices = option["choices"] as? [String], !choices.isEmpty else { return nil }
        let valid = { (v: Any?) in (v as? String).flatMap { choices.contains($0) ? $0 : nil } }
        let defaultMode = valid(defaults?["transcript_mode"]) ?? valid(option["default"]) ?? choices[0]
        return TranscriptModes(model: model, choices: choices, defaultMode: defaultMode)
    }

    /// 保存したモードのうち、このモデルに送るもの。既定のモードや、モデルが受け付けない名前なら送らない
    func requested(saved: [String: String]) -> String? {
        guard let mode = saved[model], mode != defaultMode, choices.contains(mode) else { return nil }
        return mode
    }

    /// 設定画面で選ばれているモード
    func selected(saved: [String: String]) -> String {
        requested(saved: saved) ?? defaultMode
    }
}

/// モデル ID → モード名。設定には JSON の文字列で保存する
enum SavedTranscriptModes {
    static func decode(_ json: String) -> [String: String] {
        guard let data = json.data(using: .utf8),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return dict
    }

    static func encode(_ dict: [String: String]) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(dict) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    /// モデルのモードを変えた設定。既定のモードを選んだら消す
    static func setting(_ mode: String, for modes: TranscriptModes, in json: String) -> String {
        var dict = decode(json)
        dict[modes.model] = mode == modes.defaultMode ? nil : mode
        return encode(dict)
    }
}
