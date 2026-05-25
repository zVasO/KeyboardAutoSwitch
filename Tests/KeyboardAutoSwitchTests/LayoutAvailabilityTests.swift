import Foundation
import Testing
@testable import KeyboardAutoSwitchCore

private let installedLayouts: [KeyboardLayout] = [
    KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S."),
    KeyboardLayout(id: "com.apple.keylayout.French", localizedName: "French")
]

@Test func testNilLayoutIDIsNotMissing() {
    #expect(LayoutAvailability.isMissing(layoutID: nil, in: installedLayouts) == false)
}

@Test func testEmptyStringLayoutIDIsNotMissing() {
    #expect(LayoutAvailability.isMissing(layoutID: "", in: installedLayouts) == false)
}

@Test func testInstalledLayoutIDIsNotMissing() {
    #expect(LayoutAvailability.isMissing(layoutID: "com.apple.keylayout.US", in: installedLayouts) == false)
}

@Test func testUninstalledLayoutIDIsMissing() {
    #expect(LayoutAvailability.isMissing(layoutID: "com.apple.keylayout.Ukrainian", in: installedLayouts) == true)
}
