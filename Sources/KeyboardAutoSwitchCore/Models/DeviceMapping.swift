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
