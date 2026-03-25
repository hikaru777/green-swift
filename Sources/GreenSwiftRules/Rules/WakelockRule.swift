import SwiftSyntax

public struct WakelockRule: GreenSwiftRule {
    public let identifier = "wakelock"
    public let description = "Detects isIdleTimerDisabled = true without re-enabling, preventing device sleep"
    public let energyImpact = EnergyImpact.critical

    public init() {}

    public func validate(sourceFile: SourceFileSyntax, filePath: String, source: String) -> [Violation] {
        let visitor = WakelockVisitor(
            filePath: filePath,
            converter: SourceLocationConverter(fileName: filePath, tree: sourceFile)
        )
        visitor.walk(sourceFile)
        visitor.finalize()
        return visitor.violations
    }
}

private final class WakelockVisitor: SyntaxVisitor {
    let filePath: String
    let converter: SourceLocationConverter
    var violations: [Violation] = []

    private var enabledPositions: [AbsolutePosition] = []
    private var hasDisable = false

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: InfixOperatorExprSyntax) -> SyntaxVisitorContinueKind {
        checkIdleTimer(node.trimmedDescription, position: node.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }

    override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
        checkIdleTimer(node.trimmedDescription, position: node.positionAfterSkippingLeadingTrivia)
        return .visitChildren
    }

    private func checkIdleTimer(_ text: String, position: AbsolutePosition) {
        guard text.contains("isIdleTimerDisabled") else { return }

        if text.contains("= true") || text.contains("=true") {
            enabledPositions.append(position)
        }
        if text.contains("= false") || text.contains("=false") {
            hasDisable = true
        }
    }

    func finalize() {
        guard !hasDisable else { return }
        for pos in enabledPositions {
            let loc = converter.location(for: pos)
            violations.append(Violation(
                rule: "wakelock",
                message: "isIdleTimerDisabled = true without re-enabling. Device never sleeps, draining battery. Reset to false when no longer needed.",
                file: filePath,
                line: loc.line,
                column: loc.column,
                severity: .error,
                energyImpact: .critical
            ))
        }
    }
}
