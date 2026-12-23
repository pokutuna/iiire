import AppKit
import Carbon.HIToolbox

/// 録音のホットキー。修飾キー単独 (左右を区別) か、修飾キーとキーの組み合わせ。
struct Shortcut: Codable, Hashable {
    enum Kind: String, Codable {
        case modifierOnly   // keyCode は修飾キーそのもの (右 ⌥ なら kVK_RightOption)
        case combo          // keyCode + modifiers を Carbon で登録する
    }

    var kind: Kind
    var keyCode: UInt16
    /// combo の修飾 (NSEvent.ModifierFlags の ⌃⌥⇧⌘ のみ)
    var modifiers: UInt
    /// 押したときの文字 (配列に依存するので記録時に覚えておく)
    var keyLabel: String

    static let `default` = Shortcut(kind: .modifierOnly, keyCode: UInt16(kVK_RightOption), modifiers: 0, keyLabel: "")

    var modifierFlags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: modifiers).intersection(Self.comboModifiers)
    }

    static let comboModifiers: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

    var displayName: String {
        switch kind {
        case .modifierOnly:
            return Self.modifierKeyName(keyCode) ?? "key \(keyCode)"
        case .combo:
            return Self.modifierSymbols(modifierFlags) + keyLabel
        }
    }

    /// 同じキーか。keyLabel は記録したときの配列によるので見ない
    func isSameKey(as other: Shortcut) -> Bool {
        kind == other.kind && keyCode == other.keyCode && modifierFlags == other.modifierFlags
    }

    // MARK: 保存

    func encoded() -> String {
        (try? String(data: JSONEncoder().encode(self), encoding: .utf8)) ?? ""
    }

    static func decode(_ s: String) -> Shortcut? {
        guard let data = s.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Shortcut.self, from: data)
    }

    // MARK: 表示

    /// 修飾キーの keyCode → 名前。修飾キーでなければ nil
    static func modifierKeyName(_ keyCode: UInt16) -> String? {
        switch Int(keyCode) {
        case kVK_Command: String(localized: "Left ⌘")
        case kVK_RightCommand: String(localized: "Right ⌘")
        case kVK_Option: String(localized: "Left ⌥")
        case kVK_RightOption: String(localized: "Right ⌥")
        case kVK_Control: String(localized: "Left ⌃")
        case kVK_RightControl: String(localized: "Right ⌃")
        case kVK_Shift: String(localized: "Left ⇧")
        case kVK_RightShift: String(localized: "Right ⇧")
        case kVK_Function: "fn"
        default: nil
        }
    }

    /// 修飾キーの keyCode → それが押されているときに立つフラグ
    static func modifierFlag(_ keyCode: UInt16) -> NSEvent.ModifierFlags? {
        switch Int(keyCode) {
        case kVK_Command, kVK_RightCommand: .command
        case kVK_Option, kVK_RightOption: .option
        case kVK_Control, kVK_RightControl: .control
        case kVK_Shift, kVK_RightShift: .shift
        case kVK_Function: .function
        default: nil
        }
    }

    /// 修飾キーの keyCode が、このフラグの状態で押されているか。左右のキーを区別する
    /// (反対側の同じ修飾キーが押されたままでも、離したことがわかるように)
    static func isModifierKeyDown(_ keyCode: UInt16, flags: NSEvent.ModifierFlags) -> Bool {
        let device: Int32
        switch Int(keyCode) {
        case kVK_Command: device = NX_DEVICELCMDKEYMASK
        case kVK_RightCommand: device = NX_DEVICERCMDKEYMASK
        case kVK_Option: device = NX_DEVICELALTKEYMASK
        case kVK_RightOption: device = NX_DEVICERALTKEYMASK
        case kVK_Control: device = NX_DEVICELCTLKEYMASK
        case kVK_RightControl: device = NX_DEVICERCTLKEYMASK
        case kVK_Shift: device = NX_DEVICELSHIFTKEYMASK
        case kVK_RightShift: device = NX_DEVICERSHIFTKEYMASK
        case kVK_Function: return flags.contains(.function)
        default: return false
        }
        return flags.rawValue & UInt(device) != 0
    }

    /// 修飾キーなしでは使えないキー (F キーは単独で使える)
    var lacksModifier: Bool {
        modifierFlags.isEmpty && Self.functionKeyNumber(keyCode) == nil
    }

    static func modifierSymbols(_ flags: NSEvent.ModifierFlags) -> String {
        var s = ""
        if flags.contains(.control) { s += "⌃" }
        if flags.contains(.option) { s += "⌥" }
        if flags.contains(.shift) { s += "⇧" }
        if flags.contains(.command) { s += "⌘" }
        return s
    }

    /// 文字にならないキーの名前
    static func specialKeyName(_ keyCode: UInt16) -> String? {
        switch Int(keyCode) {
        case kVK_Space: "Space"
        case kVK_Return: "↩"
        case kVK_Tab: "⇥"
        case kVK_Delete: "⌫"
        case kVK_ForwardDelete: "⌦"
        case kVK_Escape: "Esc"
        case kVK_LeftArrow: "←"
        case kVK_RightArrow: "→"
        case kVK_UpArrow: "↑"
        case kVK_DownArrow: "↓"
        case kVK_Home: "Home"
        case kVK_End: "End"
        case kVK_PageUp: "PageUp"
        case kVK_PageDown: "PageDown"
        case kVK_JIS_Eisu: String(localized: "Eisu")
        case kVK_JIS_Kana: String(localized: "Kana")
        default: functionKeyNumber(keyCode).map { "F\($0)" }
        }
    }

    static func functionKeyNumber(_ keyCode: UInt16) -> Int? {
        let fkeys = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
                     kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20]
        return fkeys.firstIndex(of: Int(keyCode)).map { $0 + 1 }
    }

    static func keyLabel(for event: NSEvent) -> String {
        if let name = specialKeyName(event.keyCode) { return name }
        // charactersIgnoringModifiers は ⇧ を無視しない (⇧8 が "*" になる) ので、修飾なしの文字を求める
        let c = event.characters(byApplyingModifiers: []) ?? event.charactersIgnoringModifiers ?? ""
        return c.isEmpty ? "key \(event.keyCode)" : c.uppercased()
    }
}

/// ホットキーの押下・解放を、キーを押した・離した時刻 (起動からの秒数) とともに通知する。
/// 修飾キー単独は NSEvent のモニタで見る (アクセシビリティ権限が必要)。組み合わせは Carbon で登録する。
@MainActor
final class HotkeyMonitor {
    var onPress: ((TimeInterval) -> Void)?
    var onRelease: ((TimeInterval) -> Void)?
    /// 修飾キーを押したまま別のキーを押した (= ショートカットの一部として使った)
    var onInterrupted: (() -> Void)?

    private var monitors: [Any] = []
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var isDown = false
    /// Carbon に登録する ID。届いたイベントがどのホットキーのものかを見分ける
    private let id: UInt32
    private static let signature = OSType(0x4949_5245) // 'IIRE'

    init(id: UInt32) {
        self.id = id
    }

    /// 登録できなければ false (他のアプリが同じ組み合わせを使っているなど)
    @discardableResult
    func start(_ shortcut: Shortcut) -> Bool {
        stop()
        switch shortcut.kind {
        case .modifierOnly:
            guard Shortcut.modifierFlag(shortcut.keyCode) != nil else { return false }
            startModifier(keyCode: shortcut.keyCode)
            return true
        case .combo:
            return startCarbon(keyCode: UInt32(shortcut.keyCode), modifiers: Self.carbonModifiers(shortcut.modifierFlags))
        }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
        if let handlerRef { RemoveEventHandler(handlerRef) }
        handlerRef = nil
        isDown = false
    }

    private static func carbonModifiers(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var m = 0
        if flags.contains(.command) { m |= cmdKey }
        if flags.contains(.option) { m |= optionKey }
        if flags.contains(.control) { m |= controlKey }
        if flags.contains(.shift) { m |= shiftKey }
        return UInt32(m)
    }

    // MARK: modifier-only

    private func startModifier(keyCode: UInt16) {
        let handleFlags: (NSEvent) -> Void = { [weak self] e in
            guard let self, e.keyCode == keyCode, !TextInserter.isSynthesized(e) else { return }
            let down = Shortcut.isModifierKeyDown(keyCode, flags: e.modifierFlags)
            if down, !isDown {
                isDown = true
                onPress?(e.timestamp)
            } else if !down, isDown {
                isDown = false
                onRelease?(e.timestamp)
            }
        }
        let handleKey: (NSEvent) -> Void = { [weak self] e in
            guard let self, isDown, !TextInserter.isSynthesized(e) else { return }
            onInterrupted?()
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: handleFlags) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: handleKey) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { handleFlags($0); return $0 }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { handleKey($0); return $0 }) { monitors.append(m) }
    }

    // MARK: Carbon hotkey

    private func startCarbon(keyCode: UInt32, modifiers: UInt32) -> Bool {
        var types = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        let me = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return noErr }
            let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userData).takeUnretainedValue()
            let kind = GetEventKind(event)
            let time = GetEventTime(event)
            var hotKey = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
            return MainActor.assumeIsolated {
                // 他の HotkeyMonitor のキーなら、そちらのハンドラに回す
                guard status == noErr, hotKey.signature == HotkeyMonitor.signature, hotKey.id == monitor.id else {
                    return OSStatus(eventNotHandledErr)
                }
                if kind == UInt32(kEventHotKeyPressed), !monitor.isDown {
                    monitor.isDown = true
                    monitor.onPress?(time)
                } else if kind == UInt32(kEventHotKeyReleased), monitor.isDown {
                    monitor.isDown = false
                    monitor.onRelease?(time)
                }
                return noErr
            }
        }, types.count, &types, me, &handlerRef)

        let hotKey = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hotKey, GetApplicationEventTarget(), 0, &hotKeyRef)
        return status == noErr
    }
}
