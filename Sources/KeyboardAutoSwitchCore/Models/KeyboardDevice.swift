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
