import Foundation
import SwiftSyntax
import SwiftParser

public struct GreenSwiftAnalyzer: Sendable {
    private let allRules: [any GreenSwiftRule]
    private let configuration: Configuration

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        self.allRules = [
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

    private var activeRules: [any GreenSwiftRule] {
        allRules.filter { !configuration.disabledRules.contains($0.identifier) }
    }

    public func analyze(filePath: String) throws -> [Violation] {
        let source = try String(contentsOfFile: filePath, encoding: .utf8)
        let sourceFile = Parser.parse(source: source)

        let violations = activeRules.flatMap { rule in
            rule.validate(sourceFile: sourceFile, filePath: filePath, source: source)
        }

        return InlineDisableFilter.filter(violations, source: source)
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

            if configuration.excludePaths.contains(where: { file.contains($0) }) {
                continue
            }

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
