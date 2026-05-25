import Foundation
import Testing
@testable import KeyboardAutoSwitchCore

private func sampleMapping(layout: String?) -> DeviceMapping {
    DeviceMapping(deviceID: "1452:610", deviceName: "Apple Internal Keyboard",
                  vendorID: 1452, productID: 610, isBuiltIn: true, layoutID: layout)
}

@Test func testUpsertAndRead() {
    let suiteName = "test.mappingstore.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = MappingStore(defaults: defaults)
    store.upsert(sampleMapping(layout: "com.apple.keylayout.French"))
    #expect(store.layoutID(for: "1452:610") == "com.apple.keylayout.French")
    #expect(store.hasMapping(for: "1452:610"))
    #expect(!store.hasMapping(for: "0:0"))
}

@Test func testSetLayoutUpdatesExisting() {
    let suiteName = "test.mappingstore.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = MappingStore(defaults: defaults)
    store.upsert(sampleMapping(layout: nil))
    store.setLayout("com.apple.keylayout.US", for: "1452:610")
    #expect(store.layoutID(for: "1452:610") == "com.apple.keylayout.US")
    store.setLayout(nil, for: "1452:610")
    #expect(store.layoutID(for: "1452:610") == nil)
    #expect(store.hasMapping(for: "1452:610")) // still mapped, just "None"
}

@Test func testPersistenceAcrossInstances() {
    let suiteName = "test.mappingstore.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = MappingStore(defaults: defaults)
    store.upsert(sampleMapping(layout: "com.apple.keylayout.French"))
    let reopened = MappingStore(defaults: defaults)
    #expect(reopened.layoutID(for: "1452:610") == "com.apple.keylayout.French")
}

@Test func testPreferencesPersistence() {
    let suiteName = "test.mappingstore.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = MappingStore(defaults: defaults)
    #expect(store.loadPreferences() == Preferences()) // defaults when empty
    var prefs = Preferences()
    prefs.launchAtLogin = true
    prefs.showNotifications = false
    store.savePreferences(prefs)
    #expect(MappingStore(defaults: defaults).loadPreferences() == prefs)
}

@Test func testAllMappingsReturnsEverything() {
    let suiteName = "test.mappingstore.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = MappingStore(defaults: defaults)
    store.upsert(sampleMapping(layout: nil))
    store.upsert(DeviceMapping(deviceID: "76:6", deviceName: "Ext", vendorID: 76, productID: 6,
                               isBuiltIn: false, layoutID: "com.apple.keylayout.US"))
    #expect(Set(store.allMappings().map(\.deviceID)) == ["1452:610", "76:6"])
}
