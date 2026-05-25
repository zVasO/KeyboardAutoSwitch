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
