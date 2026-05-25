# KeyboardAutoSwitch Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS menu-bar utility that automatically switches the system keyboard input source based on which physical keyboard is being typed on (built-in AZERTY → French, external QWERTY → U.S. International), fully configurable from a native HIG-compliant UI in English.

**Architecture:** Swift Package Manager project with a `KeyboardAutoSwitchCore` library (testable logic: models, IOKit HID monitor, Carbon TIS input-source manager, mapping persistence, pure decision logic, coordinator, app state) and a thin `KeyboardAutoSwitch` SwiftUI executable (App entry + views). The app observes keystrokes via `IOHIDManager` (observe-only), identifies the source device (VendorID/ProductID), and switches the layout via `TISSelectInputSource`. Packaged into an ad-hoc-signed `.app` bundle by a shell script — no Xcode required.

**Tech Stack:** Swift 5.9+ (Command Line Tools toolchain, no Xcode), SwiftUI (`MenuBarExtra`, `Settings`, `Table`), IOKit HID, Carbon Text Input Services, ServiceManagement (`SMAppService`), UserNotifications, UserDefaults.

**Conventions for every task:** exact file paths, complete code, TDD for pure logic, manual verification for system-integration layers (clearly marked), a commit at the end of each task. Run all `swift` commands from the repo root `/Users/vaso/Documents/GitHub/KeyboardAutoSwitch`.

> **⚠️ TESTING ENVIRONMENT OVERRIDE (read before any test step).** This machine has Command Line Tools only (no Xcode), so **`swift test` does not work** (its runner needs XCTest, which ships with Xcode). Tests therefore use **swift-testing**, run through a dedicated **executable** target. This overrides every test code block and `swift test` command shown later in this document:
> - Test files use swift-testing, NOT XCTest. Mapping: `import XCTest` → `import Foundation` + `import Testing`; `final class X: XCTestCase { func testFoo() }` → free `@Test func testFoo()`; `XCTAssertEqual(a, b)` → `#expect(a == b)`; `XCTAssertTrue(x)` → `#expect(x)`; `XCTAssertFalse(x)` → `#expect(!x)`; `XCTAssertNil(x)` → `#expect(x == nil)`; `XCTAssertNotNil(x)` → `#expect(x != nil)`; throwing tests stay `@Test func testFoo() throws`. Per-test setup like an `override func setUp()` becomes local `let` bindings inside each `@Test` function (or a fresh instance created at the top of each test).
> - The test target is the executable `KeyboardAutoSwitchTests` (already configured in `Package.swift` with `path: "Tests/KeyboardAutoSwitchTests"` and the swift-testing unsafeFlags, plus `Tests/KeyboardAutoSwitchTests/main.swift` which calls `__swiftPMEntryPoint()`). Do not change `Package.swift`'s test wiring or `main.swift`.
> - **Run tests with `swift run KeyboardAutoSwitchTests`** (runs ALL tests; exit 0 = pass, non-zero = fail). Ignore any `swift test --filter ...` command in the tasks below — just run `swift run KeyboardAutoSwitchTests` and look for your new test in the output.
> - `make test` (Task 14) must therefore run `swift run KeyboardAutoSwitchTests`, not `swift test`.

---

## File Structure

```
KeyboardAutoSwitch/
├── Package.swift
├── Makefile
├── README.md
├── .gitignore                                  (already exists)
├── Resources/Info.plist
├── scripts/build-app.sh
├── Sources/
│   ├── KeyboardAutoSwitchCore/                 (library target — all logic)
│   │   ├── Models/
│   │   │   ├── KeyboardLayout.swift
│   │   │   ├── KeyboardDevice.swift
│   │   │   ├── DeviceMapping.swift
│   │   │   ├── Preferences.swift
│   │   │   └── PermissionState.swift
│   │   ├── InputSourceManager.swift
│   │   ├── KeyboardMonitor.swift
│   │   ├── MappingStore.swift
│   │   ├── SwitchDecision.swift
│   │   ├── DefaultMappingResolver.swift
│   │   ├── NotificationService.swift
│   │   ├── LoginItemManager.swift
│   │   ├── SwitchCoordinator.swift
│   │   └── AppState.swift
│   └── KeyboardAutoSwitch/                      (executable target — UI)
│       ├── KeyboardAutoSwitchApp.swift          (@main)
│       ├── MenuBarContent.swift
│       ├── SettingsView.swift
│       ├── KeyboardsTab.swift
│       ├── GeneralTab.swift
│       └── PermissionsTab.swift
└── Tests/
    └── KeyboardAutoSwitchTests/
        ├── SwitchDecisionTests.swift
        ├── DefaultMappingResolverTests.swift
        ├── MappingStoreTests.swift
        ├── PreferencesCodableTests.swift
        └── InputSourceManagerTests.swift        (read-only integration)
```

**Responsibility boundaries:**
- *Models*: plain value types, no behavior beyond `Codable`/`Identifiable`.
- *InputSourceManager*: the only file that touches Carbon TIS.
- *KeyboardMonitor*: the only file that touches IOKit HID.
- *MappingStore*: the only file that touches `UserDefaults`.
- *SwitchDecision* / *DefaultMappingResolver*: pure functions, no side effects (fully unit-tested).
- *SwitchCoordinator*: wires monitor → decision → input source → notifier (the "engine").
- *AppState*: `ObservableObject` bridge between the engine and SwiftUI; owns store + coordinator.
- *UI files*: SwiftUI views only, no business logic.

---

## Task 1: Project scaffold + SwiftUI compile smoke test

**Files:**
- Create: `Package.swift`
- Create: `Sources/KeyboardAutoSwitchCore/Models/KeyboardLayout.swift` (temporary placeholder, replaced in Task 2)
- Create: `Sources/KeyboardAutoSwitch/KeyboardAutoSwitchApp.swift` (temporary minimal app)

- [ ] **Step 1: Create `Package.swift`**

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KeyboardAutoSwitch",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "KeyboardAutoSwitchCore"
        ),
        .executableTarget(
            name: "KeyboardAutoSwitch",
            dependencies: ["KeyboardAutoSwitchCore"]
        ),
        .testTarget(
            name: "KeyboardAutoSwitchTests",
            dependencies: ["KeyboardAutoSwitchCore"]
        )
    ]
)
```

- [ ] **Step 2: Create a temporary placeholder in the Core library so it has a source file**

File `Sources/KeyboardAutoSwitchCore/Models/KeyboardLayout.swift`:

```swift
import Foundation

public struct KeyboardLayout: Identifiable, Hashable {
    public let id: String
    public let localizedName: String

    public init(id: String, localizedName: String) {
        self.id = id
        self.localizedName = localizedName
    }
}
```

- [ ] **Step 3: Create a minimal SwiftUI app entry to prove SwiftUI compiles under Command Line Tools**

File `Sources/KeyboardAutoSwitch/KeyboardAutoSwitchApp.swift`:

```swift
import SwiftUI
import KeyboardAutoSwitchCore

@main
struct KeyboardAutoSwitchApp: App {
    var body: some Scene {
        MenuBarExtra("KeyboardAutoSwitch", systemImage: "keyboard") {
            Text("Hello")
        }
    }
}
```

- [ ] **Step 4: Build to verify the toolchain compiles SwiftUI + library + executable**

Run: `swift build`
Expected: `Build complete!` with no errors. (If SwiftUI fails to import, stop — the CLT SDK is missing frameworks; resolve before continuing.)

- [ ] **Step 5: Create the test target directory with a trivial passing test so `swift test` is wired**

File `Tests/KeyboardAutoSwitchTests/SwitchDecisionTests.swift` (temporary, expanded in Task 3):

```swift
import XCTest
@testable import KeyboardAutoSwitchCore

final class SwitchDecisionTests: XCTestCase {
    func testScaffold() {
        XCTAssertEqual(KeyboardLayout(id: "a", localizedName: "A").id, "a")
    }
}
```

- [ ] **Step 6: Run tests to verify the test target builds**

Run: `swift test`
Expected: PASS (1 test).

- [ ] **Step 7: Commit**

```bash
git add Package.swift Sources Tests
git commit -m "chore: SPM scaffold with SwiftUI executable + core library + tests"
```

---

## Task 2: Models

**Files:**
- Modify: `Sources/KeyboardAutoSwitchCore/Models/KeyboardLayout.swift` (already created in Task 1 — leave as is)
- Create: `Sources/KeyboardAutoSwitchCore/Models/KeyboardDevice.swift`
- Create: `Sources/KeyboardAutoSwitchCore/Models/DeviceMapping.swift`
- Create: `Sources/KeyboardAutoSwitchCore/Models/Preferences.swift`
- Create: `Sources/KeyboardAutoSwitchCore/Models/PermissionState.swift`
- Test: `Tests/KeyboardAutoSwitchTests/PreferencesCodableTests.swift`

- [ ] **Step 1: Write the failing Codable round-trip test**

File `Tests/KeyboardAutoSwitchTests/PreferencesCodableTests.swift`:

```swift
import XCTest
@testable import KeyboardAutoSwitchCore

final class PreferencesCodableTests: XCTestCase {
    func testPreferencesRoundTrip() throws {
        let prefs = Preferences(startMonitoringOnLaunch: true, launchAtLogin: false, showNotifications: true)
        let data = try JSONEncoder().encode(prefs)
        let decoded = try JSONDecoder().decode(Preferences.self, from: data)
        XCTAssertEqual(prefs, decoded)
    }

    func testDeviceMappingRoundTrip() throws {
        let mapping = DeviceMapping(deviceID: "1452:610", deviceName: "Apple Internal Keyboard",
                                    vendorID: 1452, productID: 610, isBuiltIn: true,
                                    layoutID: "com.apple.keylayout.French")
        let data = try JSONEncoder().encode(mapping)
        let decoded = try JSONDecoder().decode(DeviceMapping.self, from: data)
        XCTAssertEqual(mapping, decoded)
        XCTAssertEqual(decoded.id, "1452:610")
    }

    func testDefaultPreferences() {
        let prefs = Preferences()
        XCTAssertTrue(prefs.startMonitoringOnLaunch)
        XCTAssertFalse(prefs.launchAtLogin)
        XCTAssertTrue(prefs.showNotifications)
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter PreferencesCodableTests`
Expected: FAIL — `Preferences` / `DeviceMapping` not found.

- [ ] **Step 3: Create `KeyboardDevice.swift`**

File `Sources/KeyboardAutoSwitchCore/Models/KeyboardDevice.swift`:

```swift
import Foundation

/// A physical keyboard detected via IOKit HID.
/// `id` is "vendorID:productID" — stable across reconnects, used as the mapping key.
public struct KeyboardDevice: Identifiable, Hashable {
    public var id: String { "\(vendorID):\(productID)" }
    public let vendorID: Int
    public let productID: Int
    public let productName: String
    public let isBuiltIn: Bool

    public init(vendorID: Int, productID: Int, productName: String, isBuiltIn: Bool) {
        self.vendorID = vendorID
        self.productID = productID
        self.productName = productName
        self.isBuiltIn = isBuiltIn
    }
}
```

- [ ] **Step 4: Create `DeviceMapping.swift`**

File `Sources/KeyboardAutoSwitchCore/Models/DeviceMapping.swift`:

```swift
import Foundation

/// Persisted association between a keyboard device and the layout to activate for it.
/// `layoutID == nil` means "None" (do not switch for this device).
public struct DeviceMapping: Codable, Equatable, Identifiable {
    public var id: String { deviceID }
    public let deviceID: String
    public var deviceName: String
    public var vendorID: Int
    public var productID: Int
    public var isBuiltIn: Bool
    public var layoutID: String?

    public init(deviceID: String, deviceName: String, vendorID: Int, productID: Int,
                isBuiltIn: Bool, layoutID: String?) {
        self.deviceID = deviceID
        self.deviceName = deviceName
        self.vendorID = vendorID
        self.productID = productID
        self.isBuiltIn = isBuiltIn
        self.layoutID = layoutID
    }
}
```

- [ ] **Step 5: Create `Preferences.swift`**

File `Sources/KeyboardAutoSwitchCore/Models/Preferences.swift`:

```swift
import Foundation

/// User preferences (persisted). `isEnabled` is intentionally NOT here:
/// it is a runtime state initialized from `startMonitoringOnLaunch`.
public struct Preferences: Codable, Equatable {
    public var startMonitoringOnLaunch: Bool
    public var launchAtLogin: Bool
    public var showNotifications: Bool

    public init(startMonitoringOnLaunch: Bool = true,
                launchAtLogin: Bool = false,
                showNotifications: Bool = true) {
        self.startMonitoringOnLaunch = startMonitoringOnLaunch
        self.launchAtLogin = launchAtLogin
        self.showNotifications = showNotifications
    }
}
```

- [ ] **Step 6: Create `PermissionState.swift`**

File `Sources/KeyboardAutoSwitchCore/Models/PermissionState.swift`:

```swift
import Foundation

public enum PermissionState: Equatable {
    case granted
    case denied
    case unknown
}
```

- [ ] **Step 7: Run tests to verify they pass**

Run: `swift test --filter PreferencesCodableTests`
Expected: PASS (3 tests).

- [ ] **Step 8: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/Models Tests/KeyboardAutoSwitchTests/PreferencesCodableTests.swift
git commit -m "feat: core models (KeyboardDevice, DeviceMapping, Preferences, PermissionState)"
```

---

## Task 3: SwitchDecision (pure decision logic)

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/SwitchDecision.swift`
- Modify: `Tests/KeyboardAutoSwitchTests/SwitchDecisionTests.swift` (replace the Task 1 scaffold)

- [ ] **Step 1: Replace the scaffold test with the real failing tests**

File `Tests/KeyboardAutoSwitchTests/SwitchDecisionTests.swift` (overwrite entirely):

```swift
import XCTest
@testable import KeyboardAutoSwitchCore

final class SwitchDecisionTests: XCTestCase {
    func testSwitchesWhenEnabledMappedAndDifferent() {
        let target = SwitchDecision.resolve(
            deviceID: "1452:610",
            currentLayoutID: "com.apple.keylayout.US",
            layoutID: "com.apple.keylayout.French",
            isEnabled: true)
        XCTAssertEqual(target, "com.apple.keylayout.French")
    }

    func testNoSwitchWhenAlreadyOnTargetLayout() {
        let target = SwitchDecision.resolve(
            deviceID: "1452:610",
            currentLayoutID: "com.apple.keylayout.French",
            layoutID: "com.apple.keylayout.French",
            isEnabled: true)
        XCTAssertNil(target)
    }

    func testNoSwitchWhenDisabled() {
        let target = SwitchDecision.resolve(
            deviceID: "1452:610",
            currentLayoutID: "com.apple.keylayout.US",
            layoutID: "com.apple.keylayout.French",
            isEnabled: false)
        XCTAssertNil(target)
    }

    func testNoSwitchWhenNoMapping() {
        let target = SwitchDecision.resolve(
            deviceID: "99:99",
            currentLayoutID: "com.apple.keylayout.US",
            layoutID: nil,
            isEnabled: true)
        XCTAssertNil(target)
    }

    func testNoSwitchWhenMappingIsEmptyString() {
        let target = SwitchDecision.resolve(
            deviceID: "99:99",
            currentLayoutID: "com.apple.keylayout.US",
            layoutID: "",
            isEnabled: true)
        XCTAssertNil(target)
    }

    func testSwitchesWhenCurrentLayoutUnknown() {
        let target = SwitchDecision.resolve(
            deviceID: "1452:610",
            currentLayoutID: nil,
            layoutID: "com.apple.keylayout.French",
            isEnabled: true)
        XCTAssertEqual(target, "com.apple.keylayout.French")
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter SwitchDecisionTests`
Expected: FAIL — `SwitchDecision` not found.

- [ ] **Step 3: Implement `SwitchDecision`**

File `Sources/KeyboardAutoSwitchCore/SwitchDecision.swift`:

```swift
import Foundation

/// Pure decision logic: given a device's typing event, decide which layout to switch to.
/// Returns the target layout ID, or nil if no switch should happen.
public enum SwitchDecision {
    public static func resolve(deviceID: String,
                               currentLayoutID: String?,
                               layoutID: String?,
                               isEnabled: Bool) -> String? {
        guard isEnabled else { return nil }
        guard let target = layoutID, !target.isEmpty else { return nil }
        guard target != currentLayoutID else { return nil }
        return target
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter SwitchDecisionTests`
Expected: PASS (6 tests).

- [ ] **Step 5: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/SwitchDecision.swift Tests/KeyboardAutoSwitchTests/SwitchDecisionTests.swift
git commit -m "feat: pure SwitchDecision logic with full test coverage"
```

---

## Task 4: DefaultMappingResolver (smart first-launch defaults)

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/DefaultMappingResolver.swift`
- Test: `Tests/KeyboardAutoSwitchTests/DefaultMappingResolverTests.swift`

- [ ] **Step 1: Write the failing tests**

File `Tests/KeyboardAutoSwitchTests/DefaultMappingResolverTests.swift`:

```swift
import XCTest
@testable import KeyboardAutoSwitchCore

final class DefaultMappingResolverTests: XCTestCase {
    private let full = [
        KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S."),
        KeyboardLayout(id: "com.apple.keylayout.USInternational-PC", localizedName: "U.S. International – PC"),
        KeyboardLayout(id: "com.apple.keylayout.French", localizedName: "French")
    ]

    func testBuiltInDefaultsToFrench() {
        let id = DefaultMappingResolver.defaultLayoutID(isBuiltIn: true, available: full)
        XCTAssertEqual(id, "com.apple.keylayout.French")
    }

    func testExternalPrefersUSInternational() {
        let id = DefaultMappingResolver.defaultLayoutID(isBuiltIn: false, available: full)
        XCTAssertEqual(id, "com.apple.keylayout.USInternational-PC")
    }

    func testExternalFallsBackToPlainUS() {
        let layouts = [
            KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S."),
            KeyboardLayout(id: "com.apple.keylayout.French", localizedName: "French")
        ]
        let id = DefaultMappingResolver.defaultLayoutID(isBuiltIn: false, available: layouts)
        XCTAssertEqual(id, "com.apple.keylayout.US")
    }

    func testReturnsNilWhenNoTargetInstalled() {
        let layouts = [KeyboardLayout(id: "com.apple.keylayout.German", localizedName: "German")]
        XCTAssertNil(DefaultMappingResolver.defaultLayoutID(isBuiltIn: true, available: layouts))
        XCTAssertNil(DefaultMappingResolver.defaultLayoutID(isBuiltIn: false, available: layouts))
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter DefaultMappingResolverTests`
Expected: FAIL — `DefaultMappingResolver` not found.

- [ ] **Step 3: Implement `DefaultMappingResolver`**

File `Sources/KeyboardAutoSwitchCore/DefaultMappingResolver.swift`:

```swift
import Foundation

/// Picks a sensible default layout for a newly-seen device, by exact input-source ID.
/// Built-in keyboard -> French; external keyboard -> U.S. International, else plain U.S.
public enum DefaultMappingResolver {
    private static let frenchID = "com.apple.keylayout.French"
    private static let usInternationalID = "com.apple.keylayout.USInternational-PC"
    private static let usID = "com.apple.keylayout.US"

    public static func defaultLayoutID(isBuiltIn: Bool, available: [KeyboardLayout]) -> String? {
        let ids = Set(available.map(\.id))
        if isBuiltIn {
            return ids.contains(frenchID) ? frenchID : nil
        } else {
            if ids.contains(usInternationalID) { return usInternationalID }
            if ids.contains(usID) { return usID }
            return nil
        }
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter DefaultMappingResolverTests`
Expected: PASS (4 tests).

- [ ] **Step 5: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/DefaultMappingResolver.swift Tests/KeyboardAutoSwitchTests/DefaultMappingResolverTests.swift
git commit -m "feat: DefaultMappingResolver for smart first-launch layout defaults"
```

---

## Task 5: MappingStore (persistence)

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/MappingStore.swift`
- Test: `Tests/KeyboardAutoSwitchTests/MappingStoreTests.swift`

- [ ] **Step 1: Write the failing tests (using an isolated UserDefaults suite)**

File `Tests/KeyboardAutoSwitchTests/MappingStoreTests.swift`:

```swift
import XCTest
@testable import KeyboardAutoSwitchCore

final class MappingStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "test.mappingstore.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func sampleMapping(layout: String?) -> DeviceMapping {
        DeviceMapping(deviceID: "1452:610", deviceName: "Apple Internal Keyboard",
                      vendorID: 1452, productID: 610, isBuiltIn: true, layoutID: layout)
    }

    func testUpsertAndRead() {
        let store = MappingStore(defaults: defaults)
        store.upsert(sampleMapping(layout: "com.apple.keylayout.French"))
        XCTAssertEqual(store.layoutID(for: "1452:610"), "com.apple.keylayout.French")
        XCTAssertTrue(store.hasMapping(for: "1452:610"))
        XCTAssertFalse(store.hasMapping(for: "0:0"))
    }

    func testSetLayoutUpdatesExisting() {
        let store = MappingStore(defaults: defaults)
        store.upsert(sampleMapping(layout: nil))
        store.setLayout("com.apple.keylayout.US", for: "1452:610")
        XCTAssertEqual(store.layoutID(for: "1452:610"), "com.apple.keylayout.US")
        store.setLayout(nil, for: "1452:610")
        XCTAssertNil(store.layoutID(for: "1452:610"))
        XCTAssertTrue(store.hasMapping(for: "1452:610")) // still mapped, just "None"
    }

    func testPersistenceAcrossInstances() {
        let store = MappingStore(defaults: defaults)
        store.upsert(sampleMapping(layout: "com.apple.keylayout.French"))
        let reopened = MappingStore(defaults: defaults)
        XCTAssertEqual(reopened.layoutID(for: "1452:610"), "com.apple.keylayout.French")
    }

    func testPreferencesPersistence() {
        let store = MappingStore(defaults: defaults)
        XCTAssertEqual(store.loadPreferences(), Preferences()) // defaults when empty
        var prefs = Preferences()
        prefs.launchAtLogin = true
        prefs.showNotifications = false
        store.savePreferences(prefs)
        XCTAssertEqual(MappingStore(defaults: defaults).loadPreferences(), prefs)
    }

    func testAllMappingsReturnsEverything() {
        let store = MappingStore(defaults: defaults)
        store.upsert(sampleMapping(layout: nil))
        store.upsert(DeviceMapping(deviceID: "76:6", deviceName: "Ext", vendorID: 76, productID: 6,
                                   isBuiltIn: false, layoutID: "com.apple.keylayout.US"))
        XCTAssertEqual(Set(store.allMappings().map(\.deviceID)), ["1452:610", "76:6"])
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter MappingStoreTests`
Expected: FAIL — `MappingStore` not found.

- [ ] **Step 3: Implement `MappingStore`**

File `Sources/KeyboardAutoSwitchCore/MappingStore.swift`:

```swift
import Foundation

/// Persists device→layout mappings and user preferences in UserDefaults (JSON-encoded).
public final class MappingStore {
    private let defaults: UserDefaults
    private let mappingsKey = "deviceMappings.v1"
    private let prefsKey = "preferences.v1"

    private var cache: [String: DeviceMapping]

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: mappingsKey),
           let decoded = try? JSONDecoder().decode([String: DeviceMapping].self, from: data) {
            self.cache = decoded
        } else {
            self.cache = [:]
        }
    }

    // MARK: Mappings

    public func allMappings() -> [DeviceMapping] {
        Array(cache.values)
    }

    public func mapping(for deviceID: String) -> DeviceMapping? {
        cache[deviceID]
    }

    public func layoutID(for deviceID: String) -> String? {
        cache[deviceID]?.layoutID
    }

    public func hasMapping(for deviceID: String) -> Bool {
        cache[deviceID] != nil
    }

    public func upsert(_ mapping: DeviceMapping) {
        cache[mapping.deviceID] = mapping
        persistMappings()
    }

    /// Updates the layout of an existing mapping. No-op if the device is unknown.
    public func setLayout(_ layoutID: String?, for deviceID: String) {
        guard var existing = cache[deviceID] else { return }
        existing.layoutID = layoutID
        cache[deviceID] = existing
        persistMappings()
    }

    private func persistMappings() {
        if let data = try? JSONEncoder().encode(cache) {
            defaults.set(data, forKey: mappingsKey)
        }
    }

    // MARK: Preferences

    public func loadPreferences() -> Preferences {
        guard let data = defaults.data(forKey: prefsKey),
              let decoded = try? JSONDecoder().decode(Preferences.self, from: data) else {
            return Preferences()
        }
        return decoded
    }

    public func savePreferences(_ preferences: Preferences) {
        if let data = try? JSONEncoder().encode(preferences) {
            defaults.set(data, forKey: prefsKey)
        }
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter MappingStoreTests`
Expected: PASS (5 tests).

- [ ] **Step 5: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/MappingStore.swift Tests/KeyboardAutoSwitchTests/MappingStoreTests.swift
git commit -m "feat: MappingStore persistence with UserDefaults-backed tests"
```

---

## Task 6: InputSourceManager (Carbon TIS)

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/InputSourceManager.swift`
- Test: `Tests/KeyboardAutoSwitchTests/InputSourceManagerTests.swift` (read-only integration — runs against the real system, never calls `select`)

- [ ] **Step 1: Write the read-only integration test**

> Note: this test reads real installed layouts on the dev machine; it must NOT call `select()` (that would change the user's active layout). It asserts the read APIs return sane data.

File `Tests/KeyboardAutoSwitchTests/InputSourceManagerTests.swift`:

```swift
import XCTest
@testable import KeyboardAutoSwitchCore

final class InputSourceManagerTests: XCTestCase {
    func testAvailableLayoutsContainsKeyboardLayouts() {
        let manager = InputSourceManager()
        let layouts = manager.availableLayouts()
        XCTAssertFalse(layouts.isEmpty, "Expected at least one installed keyboard layout")
        XCTAssertTrue(layouts.contains { $0.id.hasPrefix("com.apple.keylayout.") },
                      "Expected at least one Apple keylayout input source")
        XCTAssertTrue(layouts.allSatisfy { !$0.localizedName.isEmpty })
    }

    func testCurrentLayoutIsReadable() {
        let manager = InputSourceManager()
        XCTAssertNotNil(manager.currentLayoutID())
    }
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter InputSourceManagerTests`
Expected: FAIL — `InputSourceManager` not found.

- [ ] **Step 3: Implement the protocol + `InputSourceManager`**

File `Sources/KeyboardAutoSwitchCore/InputSourceManager.swift`:

```swift
import Foundation
import Carbon

/// Abstraction over the system's keyboard input sources (layouts).
public protocol InputSourceManaging {
    func availableLayouts() -> [KeyboardLayout]
    func currentLayoutID() -> String?
    @discardableResult func select(layoutID: String) -> Bool
}

/// Carbon Text Input Services implementation.
public final class InputSourceManager: InputSourceManaging {
    public init() {}

    public func availableLayouts() -> [KeyboardLayout] {
        let filter: [CFString: Any] = [
            kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource as Any
        ]
        guard let cfList = TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue(),
              let sources = (cfList as NSArray) as? [TISInputSource] else {
            return []
        }
        return sources.compactMap { source in
            guard isSelectable(source),
                  let id = stringProperty(source, kTISPropertyInputSourceID) else {
                return nil
            }
            let name = stringProperty(source, kTISPropertyLocalizedName) ?? id
            return KeyboardLayout(id: id, localizedName: name)
        }
        .sorted { $0.localizedName.localizedCaseInsensitiveCompare($1.localizedName) == .orderedAscending }
    }

    public func currentLayoutID() -> String? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        return stringProperty(source, kTISPropertyInputSourceID)
    }

    @discardableResult
    public func select(layoutID: String) -> Bool {
        let filter: [CFString: Any] = [kTISPropertyInputSourceID: layoutID as Any]
        guard let cfList = TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue(),
              let sources = (cfList as NSArray) as? [TISInputSource],
              let source = sources.first else {
            return false
        }
        return TISSelectInputSource(source) == noErr
    }

    // MARK: Property bridging helpers

    private func stringProperty(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let ptr = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
    }

    private func isSelectable(_ source: TISInputSource) -> Bool {
        guard let ptr = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsSelectCapable) else {
            return false
        }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(ptr).takeUnretainedValue())
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter InputSourceManagerTests`
Expected: PASS (2 tests). If `availableLayouts()` is empty, the Carbon import or bridging is wrong — debug before proceeding.

- [ ] **Step 5: Manual verification of `select()` (NOT automated, to avoid changing system state in tests)**

This is verified end-to-end in Task 15. No action needed now beyond the passing read tests.

- [ ] **Step 6: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/InputSourceManager.swift Tests/KeyboardAutoSwitchTests/InputSourceManagerTests.swift
git commit -m "feat: InputSourceManager over Carbon TIS (read-only integration tested)"
```

---

## Task 7: KeyboardMonitor (IOKit HID) — manual verification

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/KeyboardMonitor.swift`

> This layer cannot be unit-tested (requires real hardware + Input Monitoring permission + a run loop). It is verified manually in Task 15. Here we implement and confirm it compiles.

- [ ] **Step 1: Implement `KeyboardMonitor`**

File `Sources/KeyboardAutoSwitchCore/KeyboardMonitor.swift`:

```swift
import Foundation
import IOKit
import IOKit.hid

/// Observes physical keyboards via IOHIDManager (observe-only, never seizes input).
/// Reports which device produced a keystroke and the set of connected keyboards.
public final class KeyboardMonitor {
    /// Called on the main run loop when a key-down is observed, debounced per device.
    public var onDeviceTyped: (KeyboardDevice) -> Void = { _ in }
    /// Called when the set of connected keyboards changes.
    public var onDevicesChanged: ([KeyboardDevice]) -> Void = { _ in }

    public private(set) var connectedDevices: [KeyboardDevice] = []

    private var manager: IOHIDManager?
    private var lastFire: [String: TimeInterval] = [:]
    private let debounceInterval: TimeInterval = 0.15

    public init() {}

    // MARK: Permission (Input Monitoring / "ListenEvent")

    public func permissionState() -> PermissionState {
        let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        switch access {
        case kIOHIDAccessTypeGranted: return .granted
        case kIOHIDAccessTypeDenied: return .denied
        default: return .unknown
        }
    }

    @discardableResult
    public func requestPermission() -> Bool {
        IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }

    // MARK: Lifecycle

    public func start() {
        guard manager == nil else { return }
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

        let matching: [String: Any] = [
            kIOHIDDeviceUsagePageKey: kHIDPage_GenericDesktop,
            kIOHIDDeviceUsageKey: kHIDUsage_GD_Keyboard
        ]
        IOHIDManagerSetDeviceMatching(mgr, matching as CFDictionary)

        let ctx = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterInputValueCallback(mgr, { context, _, _, value in
            guard let context else { return }
            let this = Unmanaged<KeyboardMonitor>.fromOpaque(context).takeUnretainedValue()
            this.handle(value)
        }, ctx)

        IOHIDManagerRegisterDeviceMatchingCallback(mgr, { context, _, _, _ in
            guard let context else { return }
            let this = Unmanaged<KeyboardMonitor>.fromOpaque(context).takeUnretainedValue()
            this.refreshDevices()
        }, ctx)

        IOHIDManagerRegisterDeviceRemovalCallback(mgr, { context, _, _, _ in
            guard let context else { return }
            let this = Unmanaged<KeyboardMonitor>.fromOpaque(context).takeUnretainedValue()
            this.refreshDevices()
        }, ctx)

        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = mgr
        refreshDevices()
    }

    public func stop() {
        guard let mgr = manager else { return }
        IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = nil
    }

    // MARK: Internals

    private func refreshDevices() {
        guard let mgr = manager,
              let set = IOHIDManagerCopyDevices(mgr) as? Set<IOHIDDevice> else {
            connectedDevices = []
            onDevicesChanged([])
            return
        }
        var seen = Set<String>()
        var unique: [KeyboardDevice] = []
        for hidDevice in set {
            guard let device = Self.makeDevice(from: hidDevice), !seen.contains(device.id) else { continue }
            seen.insert(device.id)
            unique.append(device)
        }
        connectedDevices = unique.sorted { $0.productName.localizedCaseInsensitiveCompare($1.productName) == .orderedAscending }
        onDevicesChanged(connectedDevices)
    }

    private func handle(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        guard IOHIDElementGetUsagePage(element) == UInt32(kHIDPage_KeyboardOrKeypad) else { return }
        guard IOHIDValueGetIntegerValue(value) != 0 else { return } // key-down only
        let hidDevice = IOHIDElementGetDevice(element)
        guard let device = Self.makeDevice(from: hidDevice) else { return }

        let now = Date().timeIntervalSinceReferenceDate
        if let last = lastFire[device.id], now - last < debounceInterval { return }
        lastFire[device.id] = now
        onDeviceTyped(device)
    }

    static func makeDevice(from device: IOHIDDevice) -> KeyboardDevice? {
        func intProp(_ key: String) -> Int? { IOHIDDeviceGetProperty(device, key as CFString) as? Int }
        func strProp(_ key: String) -> String? { IOHIDDeviceGetProperty(device, key as CFString) as? String }

        guard let vid = intProp(kIOHIDVendorIDKey), let pid = intProp(kIOHIDProductIDKey) else { return nil }
        let name = strProp(kIOHIDProductKey) ?? "Keyboard \(vid):\(pid)"
        let builtInProp = intProp("BuiltIn") == 1
        let transport = strProp(kIOHIDTransportKey) ?? ""
        let isBuiltIn = builtInProp || transport == "SPI" || transport == "FIFO"
        return KeyboardDevice(vendorID: vid, productID: pid, productName: name, isBuiltIn: isBuiltIn)
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

Run: `swift build`
Expected: `Build complete!` with no errors. (If `IOHIDCheckAccess`/`kIOHIDRequestTypeListenEvent` are unresolved, add `import IOKit.hidsystem` — but `import IOKit.hid` should suffice.)

- [ ] **Step 3: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/KeyboardMonitor.swift
git commit -m "feat: KeyboardMonitor over IOKit HID (device detection + permission + debounce)"
```

---

## Task 8: NotificationService

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/NotificationService.swift`

- [ ] **Step 1: Implement `NotificationService`**

File `Sources/KeyboardAutoSwitchCore/NotificationService.swift`:

```swift
import Foundation
import UserNotifications

/// Posts a brief notification when the layout switches. No-ops if there is no
/// bundle identifier (e.g. run as a bare binary outside the .app bundle).
public final class NotificationService {
    public init() {}

    public func requestAuthorization() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }

    public func notifySwitch(to layoutName: String) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = "Keyboard Layout"
        content.body = "Switched to \(layoutName)"
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 3: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/NotificationService.swift
git commit -m "feat: NotificationService for layout-switch alerts"
```

---

## Task 9: LoginItemManager

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/LoginItemManager.swift`

- [ ] **Step 1: Implement `LoginItemManager`**

File `Sources/KeyboardAutoSwitchCore/LoginItemManager.swift`:

```swift
import Foundation
import ServiceManagement

/// Manages "Launch at login" via SMAppService.mainApp.
/// Only functional when running from a signed .app bundle.
public enum LoginItemManager {
    public static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    @discardableResult
    public static func setEnabled(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            return false
        }
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 3: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/LoginItemManager.swift
git commit -m "feat: LoginItemManager via SMAppService"
```

---

## Task 10: SwitchCoordinator (the engine)

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/SwitchCoordinator.swift`

> Wires KeyboardMonitor → SwitchDecision → InputSourceManager → NotificationService. Verified manually in Task 15.

- [ ] **Step 1: Implement `SwitchCoordinator`**

File `Sources/KeyboardAutoSwitchCore/SwitchCoordinator.swift`:

```swift
import Foundation

/// The runtime engine: listens to keyboard activity and applies layout switches.
/// State-free decisions are delegated to `SwitchDecision`; mapping lookups are
/// delegated to the injected `layoutProvider` closure.
public final class SwitchCoordinator {
    /// Master gate: when false, no switching occurs (monitoring may still run for status).
    public var isEnabled = false
    public var showNotifications = true

    /// Resolves the configured layout ID for a given device ID (from the store).
    public var layoutProvider: (String) -> String? = { _ in nil }

    public var onDevicesChanged: ([KeyboardDevice]) -> Void = { _ in }
    public var onDeviceActivity: (KeyboardDevice) -> Void = { _ in }
    public var onLayoutChanged: (String?) -> Void = { _ in }

    private let monitor = KeyboardMonitor()
    private let inputSource: InputSourceManaging
    private let notifier: NotificationService

    public init(inputSource: InputSourceManaging, notifier: NotificationService = NotificationService()) {
        self.inputSource = inputSource
        self.notifier = notifier
        monitor.onDevicesChanged = { [weak self] devices in self?.onDevicesChanged(devices) }
        monitor.onDeviceTyped = { [weak self] device in self?.handleTyping(device) }
    }

    public func permissionState() -> PermissionState { monitor.permissionState() }

    @discardableResult
    public func requestPermission() -> Bool { monitor.requestPermission() }

    public func connectedDevices() -> [KeyboardDevice] { monitor.connectedDevices }

    public func start() { monitor.start() }
    public func stop() { monitor.stop() }

    private func handleTyping(_ device: KeyboardDevice) {
        onDeviceActivity(device)
        let current = inputSource.currentLayoutID()
        guard let target = SwitchDecision.resolve(
            deviceID: device.id,
            currentLayoutID: current,
            layoutID: layoutProvider(device.id),
            isEnabled: isEnabled
        ) else { return }

        if inputSource.select(layoutID: target) {
            onLayoutChanged(inputSource.currentLayoutID())
            if showNotifications {
                let name = inputSource.availableLayouts().first(where: { $0.id == target })?.localizedName ?? target
                notifier.notifySwitch(to: name)
            }
        }
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 3: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/SwitchCoordinator.swift
git commit -m "feat: SwitchCoordinator engine wiring monitor/decision/input source/notifier"
```

---

## Task 11: AppState (ObservableObject bridge)

**Files:**
- Create: `Sources/KeyboardAutoSwitchCore/AppState.swift`

> The SwiftUI-facing state. Owns the store + coordinator, performs default-seeding when new devices appear, and exposes user actions. Verified manually in Task 15.

- [ ] **Step 1: Implement `AppState`**

File `Sources/KeyboardAutoSwitchCore/AppState.swift`:

```swift
import Foundation
import Combine
import AppKit

/// Bridges the engine (SwitchCoordinator) and persistence (MappingStore) to SwiftUI.
public final class AppState: ObservableObject {
    // Published UI state
    @Published public private(set) var devices: [KeyboardDevice] = []
    @Published public private(set) var availableLayouts: [KeyboardLayout] = []
    @Published public private(set) var currentLayoutID: String?
    @Published public private(set) var lastDeviceID: String?
    @Published public private(set) var lastDeviceName: String?
    @Published public private(set) var permission: PermissionState = .unknown

    /// Live master toggle (menu bar). Initialized from `preferences.startMonitoringOnLaunch`.
    @Published public var isEnabled: Bool = false {
        didSet { coordinator.isEnabled = isEnabled }
    }

    @Published public private(set) var preferences: Preferences

    private let store: MappingStore
    private let inputSource: InputSourceManaging
    private let coordinator: SwitchCoordinator
    private let notifier = NotificationService()

    public init(store: MappingStore = MappingStore(),
                inputSource: InputSourceManaging = InputSourceManager()) {
        self.store = store
        self.inputSource = inputSource
        self.preferences = store.loadPreferences()
        self.coordinator = SwitchCoordinator(inputSource: inputSource)
        bootstrap()
    }

    // MARK: Bootstrap

    private func bootstrap() {
        availableLayouts = inputSource.availableLayouts()
        currentLayoutID = inputSource.currentLayoutID()
        permission = coordinator.permissionState()

        coordinator.showNotifications = preferences.showNotifications
        coordinator.layoutProvider = { [weak self] id in self?.store.layoutID(for: id) }
        coordinator.onDevicesChanged = { [weak self] devices in self?.handleDevices(devices) }
        coordinator.onDeviceActivity = { [weak self] device in
            self?.lastDeviceID = device.id
            self?.lastDeviceName = device.productName
        }
        coordinator.onLayoutChanged = { [weak self] id in self?.currentLayoutID = id }

        // Keep the persisted launchAtLogin flag in sync with the real system status.
        preferences.launchAtLogin = LoginItemManager.isEnabled

        if preferences.showNotifications {
            notifier.requestAuthorization()
        }

        if permission == .granted {
            coordinator.start()
        }
        // Triggers didSet → coordinator.isEnabled
        isEnabled = preferences.startMonitoringOnLaunch
    }

    // MARK: Device discovery + default seeding

    private func handleDevices(_ discovered: [KeyboardDevice]) {
        for device in discovered where !store.hasMapping(for: device.id) {
            let defaultLayout = DefaultMappingResolver.defaultLayoutID(
                isBuiltIn: device.isBuiltIn, available: availableLayouts)
            store.upsert(DeviceMapping(
                deviceID: device.id,
                deviceName: device.productName,
                vendorID: device.vendorID,
                productID: device.productID,
                isBuiltIn: device.isBuiltIn,
                layoutID: defaultLayout))
        }
        devices = discovered
    }

    // MARK: Mapping actions (used by the Keyboards tab)

    public func layoutID(for deviceID: String) -> String? {
        store.layoutID(for: deviceID)
    }

    public func setLayout(_ layoutID: String?, for deviceID: String) {
        store.setLayout(layoutID, for: deviceID)
        objectWillChange.send()
    }

    // MARK: Preference actions (used by the General tab)

    public func setStartMonitoringOnLaunch(_ value: Bool) {
        preferences.startMonitoringOnLaunch = value
        store.savePreferences(preferences)
    }

    public func setShowNotifications(_ value: Bool) {
        preferences.showNotifications = value
        store.savePreferences(preferences)
        coordinator.showNotifications = value
        if value { notifier.requestAuthorization() }
    }

    public func setLaunchAtLogin(_ value: Bool) {
        if LoginItemManager.setEnabled(value) {
            preferences.launchAtLogin = value
            store.savePreferences(preferences)
        } else {
            // Re-sync with reality if the system call failed.
            preferences.launchAtLogin = LoginItemManager.isEnabled
        }
    }

    // MARK: Permission actions (used by the Permissions tab)

    public func refreshPermission() {
        permission = coordinator.permissionState()
        if permission == .granted { coordinator.start() }
    }

    public func requestPermission() {
        _ = coordinator.requestPermission()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.refreshPermission()
        }
    }

    public func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Menu-bar helpers

    public var statusLine: String {
        guard permission == .granted else { return "Input Monitoring not granted" }
        let name = availableLayouts.first(where: { $0.id == currentLayoutID })?.localizedName
        return "Current: \(name ?? "Unknown")"
    }

    public var menuBarSymbolName: String {
        switch permission {
        case .granted: return isEnabled ? "keyboard.fill" : "keyboard"
        default: return "exclamationmark.triangle.fill"
        }
    }
}
```

- [ ] **Step 2: Build to verify it compiles**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 3: Commit**

```bash
git add Sources/KeyboardAutoSwitchCore/AppState.swift
git commit -m "feat: AppState bridging engine, persistence, and default seeding to SwiftUI"
```

---

## Task 12: UI — App entry + menu bar

**Files:**
- Modify: `Sources/KeyboardAutoSwitch/KeyboardAutoSwitchApp.swift` (replace the Task 1 placeholder)
- Create: `Sources/KeyboardAutoSwitch/MenuBarContent.swift`

- [ ] **Step 1: Replace the app entry**

File `Sources/KeyboardAutoSwitch/KeyboardAutoSwitchApp.swift` (overwrite entirely):

```swift
import SwiftUI
import KeyboardAutoSwitchCore

@main
struct KeyboardAutoSwitchApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(state: state)
        } label: {
            Image(systemName: state.menuBarSymbolName)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(state: state)
        }
    }
}
```

- [ ] **Step 2: Create `MenuBarContent`**

File `Sources/KeyboardAutoSwitch/MenuBarContent.swift`:

```swift
import SwiftUI
import AppKit
import KeyboardAutoSwitchCore

struct MenuBarContent: View {
    @ObservedObject var state: AppState

    var body: some View {
        Text(state.statusLine)
        if let last = state.lastDeviceName {
            Text("Last keyboard: \(last)")
        }

        Divider()

        Toggle("Automatic Switching", isOn: $state.isEnabled)
            .disabled(state.permission != .granted)

        Divider()

        SettingsLink {
            Text("Settings…")
        }
        .keyboardShortcut(",", modifiers: .command)

        Button("Quit KeyboardAutoSwitch") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
```

- [ ] **Step 3: Build to verify it compiles**

Run: `swift build`
Expected: `Build complete!` (`SettingsView` is referenced but not yet created — if the build fails only on `SettingsView`, proceed to Task 13 and build there. To keep this task self-contained, create the stub in Step 4 first.)

- [ ] **Step 4: Create a temporary `SettingsView` stub so this task builds independently**

File `Sources/KeyboardAutoSwitch/SettingsView.swift` (temporary; fully implemented in Task 13):

```swift
import SwiftUI
import KeyboardAutoSwitchCore

struct SettingsView: View {
    @ObservedObject var state: AppState
    var body: some View {
        Text("Settings")
            .frame(width: 560, height: 420)
    }
}
```

- [ ] **Step 5: Build again**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 6: Commit**

```bash
git add Sources/KeyboardAutoSwitch/KeyboardAutoSwitchApp.swift Sources/KeyboardAutoSwitch/MenuBarContent.swift Sources/KeyboardAutoSwitch/SettingsView.swift
git commit -m "feat: menu bar UI (status, master toggle, settings link, quit)"
```

---

## Task 13: UI — Settings window (Keyboards / General / Permissions)

**Files:**
- Modify: `Sources/KeyboardAutoSwitch/SettingsView.swift` (replace the stub)
- Create: `Sources/KeyboardAutoSwitch/KeyboardsTab.swift`
- Create: `Sources/KeyboardAutoSwitch/GeneralTab.swift`
- Create: `Sources/KeyboardAutoSwitch/PermissionsTab.swift`

- [ ] **Step 1: Replace `SettingsView` with the tabbed container**

File `Sources/KeyboardAutoSwitch/SettingsView.swift` (overwrite entirely):

```swift
import SwiftUI
import KeyboardAutoSwitchCore

struct SettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        TabView {
            KeyboardsTab(state: state)
                .tabItem { Label("Keyboards", systemImage: "keyboard") }
            GeneralTab(state: state)
                .tabItem { Label("General", systemImage: "gearshape") }
            PermissionsTab(state: state)
                .tabItem { Label("Permissions", systemImage: "lock.shield") }
        }
        .frame(width: 580, height: 440)
    }
}
```

- [ ] **Step 2: Create `KeyboardsTab` (native Table with a per-row layout Picker)**

File `Sources/KeyboardAutoSwitch/KeyboardsTab.swift`:

```swift
import SwiftUI
import KeyboardAutoSwitchCore

struct KeyboardsTab: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if state.permission != .granted {
                Label("Input Monitoring permission is required to detect keyboards.",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }

            if state.devices.isEmpty {
                Spacer()
                ContentUnavailableView(
                    "No Keyboards Detected",
                    systemImage: "keyboard",
                    description: Text("Connect a keyboard, or grant Input Monitoring in the Permissions tab.")
                )
                Spacer()
            } else {
                Text("Choose the layout to activate for each keyboard. The currently active keyboard is marked green.")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                Table(state.devices) {
                    TableColumn("Name") { device in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(state.lastDeviceID == device.id ? Color.green : Color.secondary.opacity(0.25))
                                .frame(width: 8, height: 8)
                            Text(device.productName)
                        }
                    }
                    TableColumn("Type") { device in
                        Text(device.isBuiltIn ? "Built-in" : "External")
                            .foregroundStyle(.secondary)
                    }
                    TableColumn("Layout") { device in
                        LayoutPicker(state: state, deviceID: device.id)
                    }
                }
            }
        }
        .padding()
    }
}

private struct LayoutPicker: View {
    @ObservedObject var state: AppState
    let deviceID: String

    var body: some View {
        Picker("", selection: binding) {
            Text("None").tag("")
            ForEach(state.availableLayouts) { layout in
                Text(layout.localizedName).tag(layout.id)
            }
        }
        .labelsHidden()
    }

    private var binding: Binding<String> {
        Binding(
            get: { state.layoutID(for: deviceID) ?? "" },
            set: { state.setLayout($0.isEmpty ? nil : $0, for: deviceID) }
        )
    }
}
```

- [ ] **Step 3: Create `GeneralTab`**

File `Sources/KeyboardAutoSwitch/GeneralTab.swift`:

```swift
import SwiftUI
import KeyboardAutoSwitchCore

struct GeneralTab: View {
    @ObservedObject var state: AppState

    var body: some View {
        Form {
            Toggle("Launch at login", isOn: Binding(
                get: { state.preferences.launchAtLogin },
                set: { state.setLaunchAtLogin($0) }))

            Toggle("Start monitoring on launch", isOn: Binding(
                get: { state.preferences.startMonitoringOnLaunch },
                set: { state.setStartMonitoringOnLaunch($0) }))

            Toggle("Show notifications on switch", isOn: Binding(
                get: { state.preferences.showNotifications },
                set: { state.setShowNotifications($0) }))
        }
        .formStyle(.grouped)
        .padding()
    }
}
```

- [ ] **Step 4: Create `PermissionsTab`**

File `Sources/KeyboardAutoSwitch/PermissionsTab.swift`:

```swift
import SwiftUI
import KeyboardAutoSwitchCore

struct PermissionsTab: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text("Input Monitoring: \(statusText)")
                    .font(.headline)
            }

            Text("KeyboardAutoSwitch needs the Input Monitoring permission to detect which physical keyboard you are typing on. It only observes keystrokes to identify the device — it never records what you type.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Request Permission") { state.requestPermission() }
                Button("Open System Settings") { state.openInputMonitoringSettings() }
                Button("Re-check") { state.refreshPermission() }
            }

            Spacer()
        }
        .padding()
    }

    private var statusText: String {
        switch state.permission {
        case .granted: return "Granted"
        case .denied: return "Denied"
        case .unknown: return "Not determined"
        }
    }

    private var statusColor: Color {
        switch state.permission {
        case .granted: return .green
        case .denied: return .red
        case .unknown: return .orange
        }
    }
}
```

- [ ] **Step 5: Build to verify everything compiles**

Run: `swift build`
Expected: `Build complete!`

- [ ] **Step 6: Commit**

```bash
git add Sources/KeyboardAutoSwitch/SettingsView.swift Sources/KeyboardAutoSwitch/KeyboardsTab.swift Sources/KeyboardAutoSwitch/GeneralTab.swift Sources/KeyboardAutoSwitch/PermissionsTab.swift
git commit -m "feat: settings window with Keyboards/General/Permissions tabs"
```

---

## Task 14: Packaging — Info.plist, build script, Makefile

**Files:**
- Create: `Resources/Info.plist`
- Create: `scripts/build-app.sh`
- Create: `Makefile`

- [ ] **Step 1: Create `Resources/Info.plist`**

File `Resources/Info.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>KeyboardAutoSwitch</string>
    <key>CFBundleDisplayName</key>
    <string>KeyboardAutoSwitch</string>
    <key>CFBundleIdentifier</key>
    <string>com.vaso.KeyboardAutoSwitch</string>
    <key>CFBundleExecutable</key>
    <string>KeyboardAutoSwitch</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHumanReadableCopyright</key>
    <string>KeyboardAutoSwitch</string>
</dict>
</plist>
```

- [ ] **Step 2: Create `scripts/build-app.sh`**

File `scripts/build-app.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

APP_NAME="KeyboardAutoSwitch"
BUNDLE_ID="com.vaso.KeyboardAutoSwitch"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RELEASE_DIR="$ROOT/.build/release"
APP="$ROOT/$APP_NAME.app"

echo "==> Building release binary"
swift build -c release --package-path "$ROOT"

echo "==> Assembling $APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$RELEASE_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

echo "==> Ad-hoc code signing"
codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"

echo "==> Done: $APP"
echo "    Move it to /Applications, then grant Input Monitoring on first run."
```

- [ ] **Step 3: Make the script executable**

Run: `chmod +x scripts/build-app.sh`
Expected: no output.

- [ ] **Step 4: Create the `Makefile`**

> Note: Makefile recipes MUST be indented with a TAB, not spaces.

File `Makefile`:

```make
.PHONY: build test app run install clean

build:
	swift build

test:
	swift run KeyboardAutoSwitchTests

app:
	./scripts/build-app.sh

run: app
	open ./KeyboardAutoSwitch.app

install: app
	rm -rf /Applications/KeyboardAutoSwitch.app
	cp -R ./KeyboardAutoSwitch.app /Applications/KeyboardAutoSwitch.app
	@echo "Installed to /Applications. Launch it, then grant Input Monitoring."

clean:
	swift package clean
	rm -rf ./KeyboardAutoSwitch.app
```

- [ ] **Step 5: Build the .app bundle**

Run: `make app`
Expected: ends with `==> Done: .../KeyboardAutoSwitch.app` and no errors. Verify the bundle exists:

Run: `ls KeyboardAutoSwitch.app/Contents/MacOS/KeyboardAutoSwitch && ls KeyboardAutoSwitch.app/Contents/Info.plist`
Expected: both paths listed.

- [ ] **Step 6: Commit**

```bash
git add Resources/Info.plist scripts/build-app.sh Makefile
git commit -m "build: Info.plist + build-app.sh + Makefile to produce ad-hoc-signed .app"
```

---

## Task 15: README + end-to-end manual verification

**Files:**
- Create: `README.md`

- [ ] **Step 1: Write `README.md` including the manual test protocol**

File `README.md`:

```markdown
# KeyboardAutoSwitch

Automatically switches the macOS keyboard layout based on **which physical keyboard** you type on.
Built-in keyboard → French, external keyboard → U.S. International (fully configurable).

Menu-bar utility. macOS 14+. No Xcode required to build (Command Line Tools only).

## Build & install

```bash
make app        # builds KeyboardAutoSwitch.app (ad-hoc signed)
make install    # copies it to /Applications
```

Then launch **KeyboardAutoSwitch** from /Applications. It appears as a keyboard icon in the menu bar (no Dock icon).

## First run: grant permission

The app needs **Input Monitoring** to detect which keyboard you type on (it only reads the
*source device* of each keystroke to identify it — it does not log what you type).

1. Open the menu-bar icon → **Settings… → Permissions**.
2. Click **Request Permission** (or **Open System Settings**).
3. In **System Settings → Privacy & Security → Input Monitoring**, enable **KeyboardAutoSwitch**.
4. Back in the app, click **Re-check**.

## Configure

- **Keyboards tab**: each detected keyboard with a layout picker. The active keyboard is marked green.
- **General tab**: launch at login, start monitoring on launch, notifications.
- **Menu bar**: master **Automatic Switching** toggle.

## Known limitation

The **first keystroke** right after switching keyboards may be interpreted with the previous
layout (the switch is applied just after that key enters the system). Subsequent keys are correct.
This is inherent to the observe-then-switch approach.

## Rebuilding

Re-running `make app`/`make install` replaces the binary; macOS may ask you to re-grant Input
Monitoring because the signature changed.

## Development

```bash
make build   # compile
make test    # run unit tests (pure logic + read-only TIS integration)
```
```

- [ ] **Step 2: Run the full test suite**

Run: `swift test`
Expected: all tests PASS (SwitchDecision, DefaultMappingResolver, MappingStore, PreferencesCodable, InputSourceManager).

- [ ] **Step 3: Build and install the app**

Run: `make install`
Expected: `Installed to /Applications.`

- [ ] **Step 4: Manual verification protocol** (requires the built-in keyboard + the external QWERTY keyboard)

Perform these checks and confirm each:

1. **Launch & menu bar:** Launch from /Applications. A keyboard icon appears in the menu bar; there is no Dock icon. (If the icon shows a warning triangle, permission is not yet granted.)
2. **Permission flow:** Settings → Permissions → Request Permission → enable in System Settings → Re-check shows **Granted** (green).
3. **Device list:** Settings → Keyboards lists both your built-in keyboard (Type: Built-in) and the external one (Type: External). The built-in row defaults to **French**, the external to **U.S. International**.
4. **Active indicator:** Type on the built-in keyboard → its row's dot turns green; type on the external → the external row's dot turns green.
5. **Core behavior — built-in:** Set menu toggle **Automatic Switching = on**. Click into any text field, type a few keys on the **built-in** keyboard → the macOS input menu (top-right) switches to **French**. (The very first key may be in the old layout — expected.)
6. **Core behavior — external:** Now type on the **external** keyboard → input switches to **U.S. International**.
7. **Reconfigure:** Change the external keyboard's picker to **U.S.**, type on it again → input switches to **U.S.** Confirms configurability.
8. **Master toggle off:** Turn **Automatic Switching = off**, type on both → no switching occurs. Turn back on → switching resumes.
9. **Notifications:** With "Show notifications on switch" on, a banner "Switched to …" appears on a switch (after you allow notifications when prompted).
10. **Launch at login:** Toggle "Launch at login" on; confirm it appears in System Settings → General → Login Items. Toggle off; confirm it's removed.
11. **Persistence:** Quit and relaunch the app → your per-keyboard layout choices are retained.

If any step fails, debug that layer (use the systematic-debugging skill), fix, re-run `make install`, and repeat.

- [ ] **Step 5: Commit**

```bash
git add README.md
git commit -m "docs: README with install, permission, and end-to-end manual test protocol"
```

---

## Self-Review (completed during plan authoring)

**Spec coverage check (spec → task):**
- Menu-bar utility, `LSUIElement`, no Dock icon → Tasks 12, 14. ✓
- Per-device mapping table, configurable layout per keyboard → Tasks 11, 13. ✓
- Device identification (VID/PID/name, built-in detection) via IOHIDManager → Task 7. ✓
- Layout switching via Carbon TIS → Task 6. ✓
- Observe-only (Option A) + first-keystroke limitation documented → Tasks 7, 15 (README). ✓
- Smart per-device first-launch defaults (built-in→French, external→U.S. International) → Tasks 4, 11. ✓
- English UI labels → Tasks 12, 13. ✓
- Launch at login (SMAppService) → Tasks 9, 13. ✓
- Start monitoring on launch → Tasks 11, 13. ✓
- Notifications on switch → Tasks 8, 10, 13. ✓
- Global on/off toggle → Tasks 11, 12. ✓
- Input Monitoring permission detection + deep link to System Settings → Tasks 7, 11, 13. ✓
- Error handling: unknown/uninstalled layout shows as "None" (picker tag ""), no crash; permission revoked → status shown, toggle disabled → Tasks 11, 12, 13. ✓
- Persistence in UserDefaults → Task 5. ✓
- Unit tests for pure logic; manual protocol for IOKit/TIS → Tasks 3, 4, 5, 6, 15. ✓
- `.app` packaging without Xcode (SPM + script + ad-hoc sign) → Task 14. ✓

**Placeholder scan:** No TBD/TODO; every code step contains complete code. ✓

**Type consistency check:** `InputSourceManaging` (protocol) implemented by `InputSourceManager`, injected into `SwitchCoordinator` and `AppState`. `SwitchDecision.resolve(deviceID:currentLayoutID:layoutID:isEnabled:)` signature identical across Tasks 3, 10. `MappingStore` methods (`layoutID(for:)`, `hasMapping(for:)`, `setLayout(_:for:)`, `upsert(_:)`, `loadPreferences()`, `savePreferences(_:)`) consistent across Tasks 5, 11. `KeyboardDevice.id` = "vendorID:productID" used as mapping key consistently. `AppState` published properties referenced by UI (`devices`, `availableLayouts`, `isEnabled`, `preferences`, `permission`, `lastDeviceID`, `statusLine`, `menuBarSymbolName`) all defined in Task 11. ✓
```
