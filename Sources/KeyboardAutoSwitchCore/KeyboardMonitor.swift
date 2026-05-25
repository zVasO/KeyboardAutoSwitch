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
