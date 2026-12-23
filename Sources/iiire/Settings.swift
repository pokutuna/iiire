import AppKit
import Carbon.HIToolbox

/// 認識モデル。speech.cpp のカタログ名 (`NAME` か、量子化の種類を選ぶ `NAME:TYPE`) をそのまま使う。
struct RecognitionModel: Identifiable, Hashable {
    let id: String
    let label: String
    /// 複数の言語を認識し、`language` オプションで選べるか (Qwen3-ASR、Cohere Transcribe)
    let takesLanguage: Bool
    /// `prompt` オプションを受け付けるか (Qwen3-ASR)
    let takesPrompt: Bool
    /// `keywords` オプションを受け付けるか (Haas)
    let takesKeywords: Bool

    static let all: [RecognitionModel] = [
        .init(id: "haas-ja-v1.5", label: String(localized: "Haas ja v1.5 (ja, fast, 0.68 GB)"), takesLanguage: false, takesPrompt: false, takesKeywords: true),
        .init(id: "haas-ja-v1.0", label: String(localized: "Haas ja v1.0 (ja, fast, 0.66 GB)"), takesLanguage: false, takesPrompt: false, takesKeywords: true),
        .init(id: "haas-ja-v1.0-dialogue", label: String(localized: "Haas ja v1.0 dialogue (ja, short replies, 0.66 GB)"), takesLanguage: false, takesPrompt: false, takesKeywords: true),
        .init(id: "reazonspeech-v2", label: "ReazonSpeech v2 (ja, 0.66 GB)", takesLanguage: false, takesPrompt: false, takesKeywords: false),
        .init(id: "parakeet-tdt_ctc-0.6b-ja", label: String(localized: "Parakeet TDT-CTC ja (ja, short utterances, 0.66 GB)"), takesLanguage: false, takesPrompt: false, takesKeywords: false),
        .init(id: "kanaria-v1.0", label: String(localized: "Kanaria v1.0 (ja, small, 0.28 GB)"), takesLanguage: false, takesPrompt: false, takesKeywords: false),
        .init(id: "qwen3-asr-0.6b", label: String(localized: "Qwen3-ASR 0.6B (multilingual, 0.84 GB)"), takesLanguage: true, takesPrompt: true, takesKeywords: false),
        .init(id: "qwen3-asr-1.7b", label: String(localized: "Qwen3-ASR 1.7B (multilingual, 2.18 GB)"), takesLanguage: true, takesPrompt: true, takesKeywords: false),
        .init(id: "cohere-transcribe-2.0", label: String(localized: "Cohere Transcribe 2.0 (multilingual, 2.29 GB)"), takesLanguage: true, takesPrompt: false, takesKeywords: false),
        .init(id: "cohere-transcribe-2.0:q4_k", label: String(localized: "Cohere Transcribe 2.0 Q4 (multilingual, 1.22 GB)"), takesLanguage: true, takesPrompt: false, takesKeywords: false),
        .init(id: "cohere-transcribe-2.0-nano", label: String(localized: "Cohere Transcribe 2.0 nano (multilingual, 0.49 GB)"), takesLanguage: true, takesPrompt: false, takesKeywords: false),
    ]

    static func find(_ id: String) -> RecognitionModel {
        all.first { $0.id == id } ?? .init(id: id, label: id, takesLanguage: false, takesPrompt: false, takesKeywords: false)
    }
}

/// 書き起こした文字列の渡し方
enum OutputMethod: String, CaseIterable, Identifiable, Codable {
    case paste          // カーソル位置にペーストし、クリップボードを元に戻す
    case pasteAndKeep   // カーソル位置にペーストし、クリップボードにも残す
    case clipboard      // クリップボードにコピーするだけ

    var id: String { rawValue }
    var label: String {
        switch self {
        case .paste: String(localized: "Type at cursor")
        case .pasteAndKeep: String(localized: "Type at cursor and keep in clipboard")
        case .clipboard: String(localized: "Copy to clipboard only")
        }
    }
}

/// ペーストの ⌘V の送り方。キーバインドを変えているアプリでは、効く送り方が違う
enum PasteKeystroke: String, CaseIterable, Identifiable, Codable {
    case rightCommand   // CGEvent で 右 ⌘ + V
    case leftCommand    // CGEvent で 左 ⌘ + V
    case appleScript    // System Events に keystroke "v" using command down を頼む
    case custom         // 記録したキー (例: ⌃Y、キー配列で ⌘V が別の位置なら ⌘ とそのキー)

    var id: String { rawValue }
    var label: String {
        switch self {
        case .rightCommand: String(localized: "⌘V with right ⌘")
        case .leftCommand: String(localized: "⌘V with left ⌘")
        case .appleScript: String(localized: "⌘V via AppleScript (System Events)")
        case .custom: String(localized: "Custom key")
        }
    }
}

extension Shortcut {
    /// ペーストの代わりに送るキーとして使えない理由。使えるなら nil。
    /// 書き起こすたびに送るので、実行や終了につながるキーは送らない
    var sendProblem: String? {
        guard kind == .combo else { return String(localized: "A modifier key alone cannot be sent.") }
        let runsOrCloses: Set<Int> = [kVK_Return, kVK_ANSI_KeypadEnter, kVK_Tab, kVK_Escape, kVK_Delete, kVK_ForwardDelete]
        if runsOrCloses.contains(Int(keyCode)) {
            return String(localized: "Return, Tab, Esc and Delete cannot be sent.")
        }
        // キー配列によって位置が違うので、記録したときの文字で見る
        if modifierFlags.contains(.command), ["Q", "W", "H", "M"].contains(keyLabel.uppercased()) {
            return String(localized: "⌘Q, ⌘W, ⌘H and ⌘M close or hide the app, so they cannot be sent.")
        }
        if lacksModifier {
            return String(localized: "Combine with ⌃, ⌥, ⇧ or ⌘ (F keys work on their own).")
        }
        return nil
    }
}

/// 入力先のアプリごとに、既定の出力の設定を上書きする。nil の項目は既定に従う
struct AppRule: Codable, Hashable, Identifiable {
    var bundleID: String
    var name: String
    var output: OutputMethod?
    var keystroke: PasteKeystroke?
    /// keystroke が custom のときに送るキー
    var customKey: Shortcut?

    var id: String { bundleID }

    static func decode(_ json: String) -> [AppRule] {
        (try? JSONDecoder().decode([AppRule].self, from: Data(json.utf8))) ?? []
    }

    static func encode(_ rules: [AppRule]) -> String {
        (try? JSONEncoder().encode(rules)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
    }
}

/// 入力先のアプリに使う出力の設定
struct OutputConfig: Equatable {
    var output: OutputMethod
    var keystroke: PasteKeystroke
    /// keystroke が custom のときに送るキー。送ってよいキーに限る
    var customKey: Shortcut? = nil

    /// 「出力」タブで保存した値から作る。
    /// custom なのにキーがない (まだ記録していない) か送れないキーなら、右 ⌘ で ⌘V を送る
    static func base(output: String, keystroke: String, customKey: String) -> OutputConfig {
        var config = OutputConfig(output: OutputMethod(rawValue: output) ?? .paste,
                                  keystroke: PasteKeystroke(rawValue: keystroke) ?? .rightCommand)
        if config.keystroke == .custom {
            if let key = Shortcut.decode(customKey), key.sendProblem == nil {
                config.customKey = key
            } else {
                config.keystroke = .rightCommand
            }
        }
        return config
    }

    /// bundleID のルールがあれば、その項目で既定を上書きする。
    /// custom なのにキーがない (まだ記録していない) か送れないキーなら、既定の送り方にする
    static func resolve(bundleID: String?, rules: [AppRule], default base: OutputConfig) -> OutputConfig {
        guard let bundleID, let rule = rules.first(where: { $0.bundleID == bundleID }) else { return base }
        var config = base
        config.output = rule.output ?? base.output
        switch rule.keystroke {
        case nil:
            break
        case .custom:
            if let key = rule.customKey, key.sendProblem == nil {
                config.keystroke = .custom
                config.customKey = key
            }
        case let k?:
            config.keystroke = k
            config.customKey = nil
        }
        return config
    }

    /// 必ずペーストする設定。「コピーするだけ」なら、送り方はそのままでペーストに変える
    var pasting: OutputConfig {
        var config = self
        if config.output == .clipboard { config.output = .paste }
        return config
    }

    /// 送り方の表示。記録したキーならそのキーも出す
    var keystrokeLabel: String {
        guard keystroke == .custom, let customKey else { return keystroke.label }
        return "\(keystroke.label) \(customKey.displayName)"
    }
}

enum SettingsKey {
    static let model = "model"
    static let language = "language"
    static let hint = "hint"
    static let transcriptModes = "transcriptModes"
    static let shortcut = "shortcut"
    static let pasteLastShortcut = "pasteLastShortcut"
    static let inputDeviceUID = "inputDeviceUID"
    static let outputMethod = "outputMethod"
    static let soundCue = "soundCue"
    static let hudPosition = "hudPosition"
    static let startSound = "startSound"
    static let doneSound = "doneSound"
    static let cancelSound = "cancelSound"
    static let speechPath = "speechPath"
    static let pasteKeyIntervalMs = "pasteKeyIntervalMs"
    static let clipboardRestoreDelayMs = "clipboardRestoreDelayMs"
    static let pasteKeystroke = "pasteKeystroke"
    static let pasteCustomKey = "pasteCustomKey"
    static let appRules = "appRules"
}

enum Defaults {
    /// 既定値。設定画面の @AppStorage の初期値もこれを使う (register した値が優先されるが、食い違わないように)
    enum Initial {
        static let model = "haas-ja-v1.5"
        static let language = "auto"
        static let outputMethod = OutputMethod.paste.rawValue
        static let soundCue = true
        static let hudPosition = CGPoint(x: 0.5, y: 0.9)
        static let startSound = "Funk"
        static let doneSound = "Glass"
        static let cancelSound = "Bottle"
        static let pasteKeyIntervalMs = 10
        static let clipboardRestoreDelayMs = 1000
        static let pasteKeystroke = PasteKeystroke.rightCommand.rawValue
        static let appRules = "[]"
        static let transcriptModes = "{}"
    }

    static func register() {
        UserDefaults.standard.register(defaults: [
            SettingsKey.model: Initial.model,
            SettingsKey.language: Initial.language,
            SettingsKey.hint: "",
            SettingsKey.transcriptModes: Initial.transcriptModes,
            SettingsKey.shortcut: "",
            SettingsKey.pasteLastShortcut: "",
            SettingsKey.inputDeviceUID: "",
            SettingsKey.outputMethod: Initial.outputMethod,
            SettingsKey.soundCue: Initial.soundCue,
            SettingsKey.startSound: Initial.startSound,
            SettingsKey.doneSound: Initial.doneSound,
            SettingsKey.cancelSound: Initial.cancelSound,
            SettingsKey.speechPath: "",
            SettingsKey.pasteKeyIntervalMs: Initial.pasteKeyIntervalMs,
            SettingsKey.clipboardRestoreDelayMs: Initial.clipboardRestoreDelayMs,
            SettingsKey.pasteKeystroke: Initial.pasteKeystroke,
            SettingsKey.pasteCustomKey: "",
            SettingsKey.appRules: Initial.appRules,
        ])
    }

    /// 文字列の設定。`defaults write` で別の型の値が入っていても落ちないように
    private static func string(_ key: String) -> String {
        UserDefaults.standard.string(forKey: key) ?? ""
    }

    static var model: RecognitionModel { .find(string(SettingsKey.model)) }
    static var language: String { string(SettingsKey.language) }
    static var hint: String { string(SettingsKey.hint) }
    /// モデルごとに選んだ書き起こしのモード
    static var transcriptModes: [String: String] { SavedTranscriptModes.decode(string(SettingsKey.transcriptModes)) }
    static var shortcut: Shortcut { Shortcut.decode(string(SettingsKey.shortcut)) ?? .default }
    /// 最後の書き起こしを貼り付けるショートカット。未設定なら nil
    static var pasteLastShortcut: Shortcut? { decodePasteLastShortcut(string(SettingsKey.pasteLastShortcut)) }
    /// 修飾キー単独は、他のショートカットを押すたびに貼り付けてしまうので使わない
    static func decodePasteLastShortcut(_ json: String) -> Shortcut? {
        guard let s = Shortcut.decode(json), s.kind == .combo, !s.lacksModifier else { return nil }
        return s
    }
    static var inputDeviceUID: String { string(SettingsKey.inputDeviceUID) }
    static var soundCue: Bool { UserDefaults.standard.bool(forKey: SettingsKey.soundCue) }
    /// 吹き出しの下辺中央を、画面の左上からの割合で保存する。未設定なら下部中央に出す
    static var hudPosition: CGPoint? {
        get {
            guard let values = UserDefaults.standard.array(forKey: SettingsKey.hudPosition) as? [Double],
                  values.count == 2, values.allSatisfy({ (0...1).contains($0) }) else { return nil }
            return CGPoint(x: values[0], y: values[1])
        }
        set {
            if let newValue {
                UserDefaults.standard.set([Double(newValue.x), Double(newValue.y)], forKey: SettingsKey.hudPosition)
            } else {
                UserDefaults.standard.removeObject(forKey: SettingsKey.hudPosition)
            }
        }
    }
    static var startSound: String { string(SettingsKey.startSound) }
    static var doneSound: String { string(SettingsKey.doneSound) }
    static var cancelSound: String { string(SettingsKey.cancelSound) }
    /// 「出力」タブの設定
    static var baseOutputConfig: OutputConfig {
        .base(output: string(SettingsKey.outputMethod), keystroke: string(SettingsKey.pasteKeystroke),
              customKey: string(SettingsKey.pasteCustomKey))
    }
    static var outputMethod: OutputMethod { baseOutputConfig.output }
    static var appRules: [AppRule] { AppRule.decode(string(SettingsKey.appRules)) }
    /// 入力先のアプリ (bundleID) に使う出力の設定
    static func outputConfig(for bundleID: String?) -> OutputConfig {
        .resolve(bundleID: bundleID, rules: appRules, default: baseOutputConfig)
    }
    static var speechPath: String { string(SettingsKey.speechPath) }

    static let pasteKeyIntervalRange = 0...100
    static let clipboardRestoreDelayRange = 100...3000
    /// ⌘V のキー入力 (⌘ 押す, V 押す, V 離す, ⌘ 離す) の間隔
    static var pasteKeyIntervalMs: Int {
        UserDefaults.standard.integer(forKey: SettingsKey.pasteKeyIntervalMs).clamped(to: pasteKeyIntervalRange)
    }
    /// ⌘V を送ってから元のクリップボードに戻すまでの時間
    static var clipboardRestoreDelayMs: Int {
        UserDefaults.standard.integer(forKey: SettingsKey.clipboardRestoreDelayMs).clamped(to: clipboardRestoreDelayRange)
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
