import Carbon.HIToolbox
import Testing
@testable import Shotpin

@Suite struct HotkeyHintTests {
    @Test func functionKeysNeedFnWhileTheTopRowIsMediaKeys() {
        #expect(HotkeyHint.needsFn(keyCode: kVK_F1, standardFunctionKeys: false))
        #expect(HotkeyHint.needsFn(keyCode: kVK_F12, standardFunctionKeys: false))
    }

    @Test func functionKeysWorkAloneAsStandardFunctionKeys() {
        #expect(!HotkeyHint.needsFn(keyCode: kVK_F1, standardFunctionKeys: true))
    }

    @Test func ordinaryKeysNeverNeedFn() {
        #expect(!HotkeyHint.needsFn(keyCode: kVK_ANSI_G, standardFunctionKeys: false))
        #expect(!HotkeyHint.needsFn(keyCode: kVK_Space, standardFunctionKeys: false))
    }

    @Test func describesTheKeysToPress() {
        #expect(HotkeyHint.keysToPress("F1", needsFn: true) == "fn + F1")
        #expect(HotkeyHint.keysToPress("⌥G", needsFn: false) == "⌥G")
    }
}
