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
