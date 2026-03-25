import Foundation

/// Filters violations based on inline disable comments.
/// Supported formats:
///   // greenswift:disable:next <rule_id>
///   // greenswift:disable:this <rule_id>
///   // greenswift:disable <rule_id>  (disables for entire file)
public enum InlineDisableFilter {
    public static func filter(_ violations: [Violation], source: String) -> [Violation] {
        let lines = source.components(separatedBy: .newlines)
        var fileDisabledRules: Set<String> = []
        var nextLineDisabled: [Int: Set<String>] = [:]  // line number -> disabled rules
        var thisLineDisabled: [Int: Set<String>] = [:]

        for (index, line) in lines.enumerated() {
            let lineNumber = index + 1
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if let range = trimmed.range(of: "greenswift:disable:next") {
                let rulesPart = trimmed[range.upperBound...].trimmingCharacters(in: .whitespaces)
                let rules = parseRuleIds(rulesPart)
                let targetLine = lineNumber + 1
                nextLineDisabled[targetLine, default: []].formUnion(rules)
            }

            if let range = trimmed.range(of: "greenswift:disable:this") {
                let rulesPart = trimmed[range.upperBound...].trimmingCharacters(in: .whitespaces)
                let rules = parseRuleIds(rulesPart)
                thisLineDisabled[lineNumber, default: []].formUnion(rules)
            }

            if let range = trimmed.range(of: "greenswift:disable "),
               !trimmed.contains("greenswift:disable:") {
                let rulesPart = trimmed[range.upperBound...].trimmingCharacters(in: .whitespaces)
                let rules = parseRuleIds(rulesPart)
                fileDisabledRules.formUnion(rules)
            }
        }

        return violations.filter { violation in
            if fileDisabledRules.contains(violation.rule) || fileDisabledRules.contains("all") {
                return false
            }
            if let disabled = nextLineDisabled[violation.line],
               disabled.contains(violation.rule) || disabled.contains("all") {
                return false
            }
            if let disabled = thisLineDisabled[violation.line],
               disabled.contains(violation.rule) || disabled.contains("all") {
                return false
            }
            return true
        }
    }

    private static func parseRuleIds(_ text: String) -> Set<String> {
        let cleaned = text.components(separatedBy: "//").first ?? text
        let ids = cleaned.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespaces)
        }
        return Set(ids.filter { !$0.isEmpty })
    }
}
