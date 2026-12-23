import Foundation
import Yams

enum RimeYAML {
    /// Rime colors are scalar strings, including unquoted BGR and ABGR hex values.
    /// Keep their literal form (including leading zeroes) rather than converting
    /// them to decimal integers when loading a configuration.
    static func load(_ yaml: String) throws -> Any? {
        var scalars = Constructor.defaultScalarMap
        let defaultInteger = scalars[.int]
        scalars[.int] = { scalar in
            let text = scalar.string
            let digits = text.dropFirst(2)
            if text.hasPrefix("0x") && [6, 8].contains(digits.count)
                && digits.allSatisfy({ "0123456789abcdefABCDEF".contains($0) }) {
                return text
            }
            return defaultInteger?(scalar)
        }
        return try Yams.load(yaml: yaml, .default, Constructor(scalars))
    }
}
