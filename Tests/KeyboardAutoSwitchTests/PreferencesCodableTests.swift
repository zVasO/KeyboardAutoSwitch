import Foundation
import Testing
@testable import KeyboardAutoSwitchCore

@Test func testPreferencesRoundTrip() throws {
    let prefs = Preferences(startMonitoringOnLaunch: true, launchAtLogin: false, showNotifications: true)
    let data = try JSONEncoder().encode(prefs)
    let decoded = try JSONDecoder().decode(Preferences.self, from: data)
    #expect(prefs == decoded)
}

@Test func testDeviceMappingRoundTrip() throws {
    let mapping = DeviceMapping(deviceID: "1452:610", deviceName: "Apple Internal Keyboard",
                                vendorID: 1452, productID: 610, isBuiltIn: true,
                                layoutID: "com.apple.keylayout.French")
    let data = try JSONEncoder().encode(mapping)
    let decoded = try JSONDecoder().decode(DeviceMapping.self, from: data)
    #expect(mapping == decoded)
    #expect(decoded.id == "1452:610")
}

@Test func testDefaultPreferences() {
    let prefs = Preferences()
    #expect(prefs.startMonitoringOnLaunch == true)
    #expect(prefs.launchAtLogin == false)
    #expect(prefs.showNotifications == true)
}
