import Foundation

/// Determines whether a device's configured layout is missing (mapped to a
/// layout ID that is no longer installed). Returns false for "None" (nil/empty).
public enum LayoutAvailability {
    public static func isMissing(layoutID: String?, in available: [KeyboardLayout]) -> Bool {
        guard let id = layoutID, !id.isEmpty else { return false }
        return !available.contains { $0.id == id }
    }
}
