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
