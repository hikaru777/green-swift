import SwiftSyntax

public struct HighFrequencyTimerRule: GreenSwiftRule {
    public let identifier = "high_frequency_timer"
    public let description = "Detects Timer with interval below 0.1 seconds, which drains battery significantly"
    public let energyImpact = EnergyImpact.high

    public init() {}

    public func validate(sourceFile: SourceFileSyntax, filePath: String, source: String) -> [Violation] {
        let visitor = Visitor(filePath: filePath, converter: SourceLocationConverter(fileName: filePath, tree: sourceFile))
        visitor.walk(sourceFile)
        return visitor.violations
    }
}

private final class Visitor: SyntaxVisitor {
    let filePath: String
    let converter: SourceLocationConverter
    var violations: [Violation] = []

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard isTimerScheduledTimer(node) else { return .visitChildren }

        for argument in node.arguments {
            let label = argument.label?.text
            guard label == "timeInterval" || label == "withTimeInterval" else { continue }

            if let value = extractDoubleValue(argument.expression), value < 0.1 {
                let loc = converter.location(for: node.positionAfterSkippingLeadingTrivia)
                violations.append(Violation(
                    rule: "high_frequency_timer",
                    message: "Timer interval \(value)s is below 0.1s. High-frequency timers drain battery. Consider a longer interval or CADisplayLink.",
                    file: filePath,
                    line: loc.line,
                    column: loc.column,
                    severity: .warning,
                    energyImpact: .high
                ))
            }
        }
        return .visitChildren
    }

    private func isTimerScheduledTimer(_ node: FunctionCallExprSyntax) -> Bool {
        let text = node.calledExpression.trimmedDescription
        return text.contains("Timer.scheduledTimer") || text.contains("Timer.init")
    }

    private func extractDoubleValue(_ expr: ExprSyntax) -> Double? {
        if let floatLiteral = expr.as(FloatLiteralExprSyntax.self) {
            return Double(floatLiteral.literal.text)
        }
        if let intLiteral = expr.as(IntegerLiteralExprSyntax.self) {
            return Double(intLiteral.literal.text)
        }
        return nil
    }
}
