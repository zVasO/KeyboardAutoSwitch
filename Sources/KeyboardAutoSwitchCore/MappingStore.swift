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
