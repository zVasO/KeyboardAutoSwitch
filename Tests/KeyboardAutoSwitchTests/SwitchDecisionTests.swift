import Foundation
import Testing
@testable import KeyboardAutoSwitchCore

@Test func testSwitchesWhenEnabledMappedAndDifferent() {
    let target = SwitchDecision.resolve(
        deviceID: "1452:610",
        currentLayoutID: "com.apple.keylayout.US",
        layoutID: "com.apple.keylayout.French",
        isEnabled: true)
    #expect(target == "com.apple.keylayout.French")
}

@Test func testNoSwitchWhenAlreadyOnTargetLayout() {
    let target = SwitchDecision.resolve(
        deviceID: "1452:610",
        currentLayoutID: "com.apple.keylayout.French",
        layoutID: "com.apple.keylayout.French",
        isEnabled: true)
    #expect(target == nil)
}

@Test func testNoSwitchWhenDisabled() {
    let target = SwitchDecision.resolve(
        deviceID: "1452:610",
        currentLayoutID: "com.apple.keylayout.US",
        layoutID: "com.apple.keylayout.French",
        isEnabled: false)
    #expect(target == nil)
}

@Test func testNoSwitchWhenNoMapping() {
    let target = SwitchDecision.resolve(
        deviceID: "99:99",
        currentLayoutID: "com.apple.keylayout.US",
        layoutID: nil,
        isEnabled: true)
    #expect(target == nil)
}

@Test func testNoSwitchWhenMappingIsEmptyString() {
    let target = SwitchDecision.resolve(
        deviceID: "99:99",
        currentLayoutID: "com.apple.keylayout.US",
        layoutID: "",
        isEnabled: true)
    #expect(target == nil)
}

@Test func testSwitchesWhenCurrentLayoutUnknown() {
    let target = SwitchDecision.resolve(
        deviceID: "1452:610",
        currentLayoutID: nil,
        layoutID: "com.apple.keylayout.French",
        isEnabled: true)
    #expect(target == "com.apple.keylayout.French")
}
