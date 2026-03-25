import SwiftSyntax

public struct UnboundedBackgroundNetworkRule: GreenSwiftRule {
    public let identifier = "unbounded_background_network"
    public let description = "Detects beginBackgroundTask usage without BGTaskScheduler"
    public let energyImpact = EnergyImpact.high

    public init() {}

    public func validate(sourceFile: SourceFileSyntax, filePath: String, source: String) -> [Violation] {
        let visitor = Visitor(filePath: filePath, converter: SourceLocationConverter(fileName: filePath, tree: sourceFile))
        visitor.walk(sourceFile)
        visitor.finalize()
        return visitor.violations
    }
}

private final class Visitor: SyntaxVisitor {
    let filePath: String
    let converter: SourceLocationConverter
    var violations: [Violation] = []

    private var beginBackgroundTaskPositions: [AbsolutePosition] = []
    private var hasBGTaskScheduler = false

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let text = node.calledExpression.trimmedDescription

        if text.contains("beginBackgroundTask") {
            beginBackgroundTaskPositions.append(node.positionAfterSkippingLeadingTrivia)
        }

        if text.contains("BGTaskScheduler") {
            hasBGTaskScheduler = true
        }

        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        if node.trimmedDescription.contains("BGTaskScheduler") {
            hasBGTaskScheduler = true
        }
        return .visitChildren
    }

    func finalize() {
        guard !hasBGTaskScheduler else { return }
        for pos in beginBackgroundTaskPositions {
            let loc = converter.location(for: pos)
            violations.append(Violation(
                rule: "unbounded_background_network",
                message: "beginBackgroundTask without BGTaskScheduler. Prefer BGAppRefreshTask or BGProcessingTask for scheduled background work.",
                file: filePath,
                line: loc.line,
                column: loc.column,
                severity: .warning,
                energyImpact: .high
            ))
        }
    }
}
