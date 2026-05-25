import Foundation
import Testing
@testable import KeyboardAutoSwitchCore

@Test func testAvailableLayoutsContainsKeyboardLayouts() {
    let manager = InputSourceManager()
    let layouts = manager.availableLayouts()
    #expect(!layouts.isEmpty, "Expected at least one installed keyboard layout")
    #expect(layouts.contains { $0.id.hasPrefix("com.apple.keylayout.") },
            "Expected at least one Apple keylayout input source")
    #expect(layouts.allSatisfy { !$0.localizedName.isEmpty })
}

@Test func testCurrentLayoutIsReadable() {
    let manager = InputSourceManager()
    #expect(manager.currentLayoutID() != nil)
}
