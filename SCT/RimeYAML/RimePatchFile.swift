import Foundation
import Yams

/// Reads the current patch from disk before changing it. An existing file
/// which cannot be read or parsed must never be treated as a blank patch.
enum RimePatchFile {
    enum InvalidConfig: LocalizedError {
        case rootNotMapping
        case patchNotMapping

        var errorDescription: String? {
            switch self {
            case .rootNotMapping: return "自定义配置不是 YAML 映射"
            case .patchNotMapping: return "自定义配置中的 patch 不是 YAML 映射"
            }
        }
    }

    static func read(_ url: URL) throws -> [String: Any] {
        let text: String
        do {
            text = try String(contentsOf: url, encoding: .utf8)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return [:]
        }

        guard let yaml = try RimeYAML.load(text) else { return [:] }
        guard let root = yaml as? [String: Any] else {
            throw InvalidConfig.rootNotMapping
        }
        if let patch = root["patch"], !(patch is NSNull), !(patch is [String: Any]) {
            throw InvalidConfig.patchNotMapping
        }
        return root
    }

    /// Writes only when the edit reports a change, preserving all other root
    /// keys and reading the latest patch even when the GUI has cached old values.
    static func edit(_ url: URL, _ edit: (inout [String: Any]) -> Bool) throws {
        var root = try read(url)
        var patch = root["patch"] as? [String: Any] ?? [:]
        guard edit(&patch) else { return }
        root["patch"] = patch
        let yaml = try Yams.dump(object: root, width: -1, allowUnicode: true, sortKeys: true)
        try yaml.write(to: url, atomically: true, encoding: .utf8)
    }

    static func set(_ value: Any, for path: String, in patch: inout [String: Any]) {
        // Rime applies path operators at the patch root. They are not nested
        // dictionaries and must not replace the list they operate on.
        if isPatchOperator(path) {
            patch[path] = value
        } else {
            _ = set(value, for: path, in: &patch, nested: false)
        }
    }

    private static func set(_ value: Any, for path: String, in patch: inout [String: Any], nested: Bool) -> Bool {
        var found = false
        for key in Array(patch.keys) {
            if key == path {
                patch[key] = value
                found = true
            } else if path.hasPrefix(key + "/"), var child = patch[key] as? [String: Any] {
                // Update the existing nested representation without flattening
                // (and potentially changing the meaning of) unrelated patches.
                if set(value, for: String(path.dropFirst(key.count + 1)), in: &child, nested: true) {
                    patch[key] = child
                    found = true
                }
            } else if value is [String: Any], key.hasPrefix(path + "/"),
                      !isPatchOperator(String(key.dropFirst(path.count + 1))) {
                // A whole dictionary edit replaces its ordinary child overrides.
                // Keep independently specified Rime append/array operations.
                patch.removeValue(forKey: key)
            }
        }
        guard !found else { return true }

        if nested, let slash = path.firstIndex(of: "/") {
            let head = String(path[..<slash])
            let tail = String(path[path.index(after: slash)...])
            // Do not overwrite a scalar/list in order to create a dictionary.
            if let existing = patch[head], !(existing is [String: Any]) {
                return false
            }
            var child = patch[head] as? [String: Any] ?? [:]
            guard set(value, for: tail, in: &child, nested: true) else { return false }
            patch[head] = child
        } else {
            patch[path] = value
        }
        return true
    }

    @discardableResult
    static func remove(_ path: String, from patch: inout [String: Any]) -> Bool {
        var removed = false
        for key in Array(patch.keys) {
            if key == path || (key.hasPrefix(path + "/")
                && !isPatchOperator(String(key.dropFirst(path.count + 1)))) {
                patch.removeValue(forKey: key)
                removed = true
            } else if path.hasPrefix(key + "/"), var child = patch[key] as? [String: Any],
                      remove(String(path.dropFirst(key.count + 1)), from: &child) {
                if child.isEmpty {
                    patch.removeValue(forKey: key)
                } else {
                    patch[key] = child
                }
                removed = true
            }
        }
        return removed
    }

    private static func isPatchOperator(_ path: String) -> Bool {
        path.split(separator: "/").contains { $0 == "+" || $0 == "=" || $0.hasPrefix("@") }
    }
}
