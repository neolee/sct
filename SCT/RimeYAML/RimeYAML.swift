import Yams

enum RimeYAML {
    /// Keep unquoted BGR/ABGR literals at Rime color keys as strings,
    /// without changing numeric values at unrelated YAML keys.
    static func load(_ yaml: String) throws -> Any? {
        guard let root = try Yams.compose(yaml: yaml) else { return nil }
        return preservingColors(in: root).any
    }

    private static func preservingColors(in node: Node, key: String? = nil) -> Node {
        switch node {
        case .mapping(var mapping):
            for index in mapping.indices {
                let entry = mapping[index]
                mapping[index] = (entry.key, preservingColors(in: entry.value, key: entry.key.string))
            }
            return .mapping(mapping)
        case .sequence(var sequence):
            for index in sequence.indices {
                sequence[index] = preservingColors(in: sequence[index])
            }
            return .sequence(sequence)
        case .scalar(let scalar):
            guard let leaf = key?.split(separator: "/").last, leaf.hasSuffix("_color"),
                  scalar.style == .plain, node.tag == Tag(.int) else { return node }
            let text = scalar.string
            let digits = text.dropFirst(2)
            guard text.hasPrefix("0x"), [6, 8].contains(digits.count),
                  digits.allSatisfy({ "0123456789abcdefABCDEF".contains($0) }) else { return node }
            return Node(text, Tag(.str), .singleQuoted)
        case .alias:
            return node
        }
    }
}
