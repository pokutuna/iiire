import AppKit
import Carbon.HIToolbox
import XCTest
@testable import iiire

/// 最後の書き起こしを貼り付けるショートカットの、キーの見分け方を確かめる
@MainActor
final class PasteLastTests: XCTestCase {
    private func combo(_ keyCode: Int, _ flags: NSEvent.ModifierFlags, _ label: String) -> Shortcut {
        Shortcut(kind: .combo, keyCode: UInt16(keyCode), modifiers: flags.rawValue, keyLabel: label)
    }

    /// 登録したキーを押したときに Carbon から届くイベントを、キーを押さずに送る
    private func send(_ kind: Int, id: UInt32) {
        var event: EventRef?
        CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kind), 0, 0, &event)
        var hotKey = EventHotKeyID(signature: 0x4949_5245, id: id)
        SetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                          MemoryLayout<EventHotKeyID>.size, &hotKey)
        SendEventToEventTarget(event, GetApplicationEventTarget())
        ReleaseEvent(event)
    }

    func testTwoHotkeysDoNotReceiveEachOthersEvents() {
        let first = HotkeyMonitor(id: 101), second = HotkeyMonitor(id: 102)
        defer { first.stop(); second.stop() }
        var log: [String] = []
        first.onPress = { _ in log.append("first down") }
        first.onRelease = { _ in log.append("first up") }
        second.onPress = { _ in log.append("second down") }
        second.onRelease = { _ in log.append("second up") }
        let all: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
        first.start(combo(kVK_F19, all, "F19"))
        second.start(combo(kVK_F20, all, "F20"))

        send(kEventHotKeyPressed, id: 101)
        send(kEventHotKeyReleased, id: 101)
        XCTAssertEqual(log, ["first down", "first up"])
        send(kEventHotKeyPressed, id: 102)
        send(kEventHotKeyReleased, id: 102)
        XCTAssertEqual(log, ["first down", "first up", "second down", "second up"])
    }

    func testSameKeyIgnoresLabel() {
        let key = combo(kVK_ANSI_8, [.option, .command], "8")
        XCTAssertTrue(key.isSameKey(as: combo(kVK_ANSI_8, [.option, .command], "*")))
        XCTAssertFalse(key.isSameKey(as: combo(kVK_ANSI_8, [.option, .command, .shift], "8")))
    }

    func testSavedShortcutMustBeACombo() {
        let key = combo(kVK_ANSI_8, [.option, .command], "8")
        XCTAssertEqual(Defaults.decodePasteLastShortcut(key.encoded()), key)
        XCTAssertNil(Defaults.decodePasteLastShortcut(""))
        XCTAssertNil(Defaults.decodePasteLastShortcut(Shortcut.default.encoded()))
        XCTAssertNil(Defaults.decodePasteLastShortcut(combo(kVK_ANSI_8, [], "8").encoded()))
    }

    /// 送るキーが、録音と貼り付けのどちらのホットキーと同じでも気づく
    func testSendingEitherHotkeyIsDetected() {
        let record = combo(kVK_ANSI_8, [.option, .command], "8")
        let pasteLast = combo(kVK_ANSI_V, [.control, .command], "V")
        func sends(_ key: Shortcut) -> Bool {
            TextInserter.sendsHotkey(OutputConfig(output: .paste, keystroke: .custom, customKey: key), hotkeys: [record, pasteLast])
        }
        XCTAssertTrue(sends(record))
        XCTAssertTrue(sends(pasteLast))
        XCTAssertFalse(sends(combo(kVK_ANSI_V, [.command], "V")))
    }

    func testPastingOnlyReplacesClipboardOutput() {
        XCTAssertEqual(OutputConfig(output: .clipboard, keystroke: .leftCommand).pasting,
                       OutputConfig(output: .paste, keystroke: .leftCommand))
        for output in OutputMethod.allCases where output != .clipboard {
            let config = OutputConfig(output: output, keystroke: .rightCommand)
            XCTAssertEqual(config.pasting, config)
        }
    }
}
