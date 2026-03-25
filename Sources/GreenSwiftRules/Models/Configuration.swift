import Foundation

public struct Configuration: Sendable {
    public let disabledRules: Set<String>
    public let threshold: Int
    public let excludePaths: [String]

    public init(
        disabledRules: Set<String> = [],
        threshold: Int = 0,
        excludePaths: [String] = []
    ) {
        self.disabledRules = disabledRules
        self.threshold = threshold
        self.excludePaths = excludePaths
    }

    public static func load(from path: String) -> Configuration {
        guard let data = FileManager.default.contents(atPath: path),
              let content = String(data: data, encoding: .utf8) else {
            return Configuration()
        }
        return parse(yaml: content)
    }

    public static func discover(in directory: String) -> Configuration {
        let candidates = [
            (directory as NSString).appendingPathComponent(".greenswift.yml"),
            (directory as NSString).appendingPathComponent(".greenswift.yaml"),
        ]
        for candidate in candidates {
            if FileManager.default.fileExists(atPath: candidate) {
                return load(from: candidate)
            }
        }
        return Configuration()
    }

    // Minimal YAML parser — no dependency needed for simple key: value pairs
    static func parse(yaml content: String) -> Configuration {
        var disabledRules: Set<String> = []
        var threshold = 0
        var excludePaths: [String] = []
        var currentSection = ""

        for line in content.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

            if trimmed.hasSuffix(":") && !trimmed.hasPrefix("-") {
                currentSection = String(trimmed.dropLast()).trimmingCharacters(in: .whitespaces)
                continue
            }

            if trimmed.hasPrefix("- ") {
                let value = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                switch currentSection {
                case "disabled_rules":
                    disabledRules.insert(value)
                case "exclude":
                    excludePaths.append(value)
                default:
                    break
                }
                continue
            }

            if trimmed.contains(":") {
                let parts = trimmed.split(separator: ":", maxSplits: 1)
                if parts.count == 2 {
                    let key = parts[0].trimmingCharacters(in: .whitespaces)
                    let value = parts[1].trimmingCharacters(in: .whitespaces)
                    if key == "threshold", let num = Int(value) {
                        threshold = num
                    }
                }
            }
        }

        return Configuration(
            disabledRules: disabledRules,
            threshold: threshold,
            excludePaths: excludePaths
        )
    }
}
