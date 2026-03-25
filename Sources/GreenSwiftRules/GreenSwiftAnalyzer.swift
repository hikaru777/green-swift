import Foundation
import SwiftSyntax
import SwiftParser

public struct GreenSwiftAnalyzer: Sendable {
    private let rules: [any GreenSwiftRule]

    public init() {
        self.rules = [
            HighFrequencyTimerRule(),
            AlwaysOnGPSRule(),
            UnboundedBackgroundNetworkRule(),
            InefficientImageDecodingRule(),
            ExcessiveAnimationRule(),
            CoreDataBatchFetchRule(),
            CombineLeakRule(),
            WakelockRule(),
        ]
    }

    public func analyze(filePath: String) throws -> [Violation] {
        let source = try String(contentsOfFile: filePath, encoding: .utf8)
        let sourceFile = Parser.parse(source: source)

        return rules.flatMap { rule in
            rule.validate(sourceFile: sourceFile, filePath: filePath, source: source)
        }
    }

    public func analyzeDirectory(path: String) throws -> EnergyScore {
        let fm = FileManager.default
        var allViolations: [Violation] = []

        guard let enumerator = fm.enumerator(atPath: path) else {
            return EnergyScore(violations: [])
        }

        while let file = enumerator.nextObject() as? String {
            guard file.hasSuffix(".swift"),
                  !file.contains(".build/"),
                  !file.contains("Tests/") else { continue }
            let fullPath = (path as NSString).appendingPathComponent(file)
            do {
                let violations = try analyze(filePath: fullPath)
                allViolations.append(contentsOf: violations)
            } catch {
                // Skip files that can't be read
            }
        }

        return EnergyScore(violations: allViolations)
    }
}
