import Foundation
import Testing
@testable import KeyboardAutoSwitchCore

@Test func testBuiltInDefaultsToFrench() {
    let full = [
        KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S."),
        KeyboardLayout(id: "com.apple.keylayout.USInternational-PC", localizedName: "U.S. International – PC"),
        KeyboardLayout(id: "com.apple.keylayout.French", localizedName: "French")
    ]
    let id = DefaultMappingResolver.defaultLayoutID(isBuiltIn: true, available: full)
    #expect(id == "com.apple.keylayout.French")
}

@Test func testExternalPrefersUSInternational() {
    let full = [
        KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S."),
        KeyboardLayout(id: "com.apple.keylayout.USInternational-PC", localizedName: "U.S. International – PC"),
        KeyboardLayout(id: "com.apple.keylayout.French", localizedName: "French")
    ]
    let id = DefaultMappingResolver.defaultLayoutID(isBuiltIn: false, available: full)
    #expect(id == "com.apple.keylayout.USInternational-PC")
}

@Test func testExternalFallsBackToPlainUS() {
    let layouts = [
        KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S."),
        KeyboardLayout(id: "com.apple.keylayout.French", localizedName: "French")
    ]
    let id = DefaultMappingResolver.defaultLayoutID(isBuiltIn: false, available: layouts)
    #expect(id == "com.apple.keylayout.US")
}

@Test func testReturnsNilWhenNoTargetInstalled() {
    let layouts = [KeyboardLayout(id: "com.apple.keylayout.German", localizedName: "German")]
    #expect(DefaultMappingResolver.defaultLayoutID(isBuiltIn: true, available: layouts) == nil)
    #expect(DefaultMappingResolver.defaultLayoutID(isBuiltIn: false, available: layouts) == nil)
}
