import SwiftSyntax

public struct CoreDataBatchFetchRule: GreenSwiftRule {
    public let identifier = "core_data_batch_fetch"
    public let description = "Detects NSFetchRequest without fetchBatchSize, which loads all objects into memory"
    public let energyImpact = EnergyImpact.medium

    public init() {}

    public func validate(sourceFile: SourceFileSyntax, filePath: String, source: String) -> [Violation] {
        let visitor = CoreDataBatchFetchVisitor(
            filePath: filePath,
            converter: SourceLocationConverter(fileName: filePath, tree: sourceFile)
        )
        visitor.walk(sourceFile)
        visitor.finalize()
        return visitor.violations
    }
}

private final class CoreDataBatchFetchVisitor: SyntaxVisitor {
    let filePath: String
    let converter: SourceLocationConverter
    var violations: [Violation] = []

    private var fetchRequestPositions: [AbsolutePosition] = []
    private var hasBatchSize = false

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let text = node.calledExpression.trimmedDescription
        if text.contains("NSFetchRequest") {
            fetchRequestPositions.append(node.positionAfterSkippingLeadingTrivia)
        }
        return .visitChildren
    }

    override func visit(_ node: InfixOperatorExprSyntax) -> SyntaxVisitorContinueKind {
        if node.trimmedDescription.contains("fetchBatchSize") {
            hasBatchSize = true
        }
        return .visitChildren
    }

    override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
        if node.trimmedDescription.contains("fetchBatchSize") {
            hasBatchSize = true
        }
        return .visitChildren
    }

    func finalize() {
        guard !fetchRequestPositions.isEmpty, !hasBatchSize else { return }
        for pos in fetchRequestPositions {
            let loc = converter.location(for: pos)
            violations.append(Violation(
                rule: "core_data_batch_fetch",
                message: "NSFetchRequest without fetchBatchSize loads all objects into memory. Set fetchBatchSize to reduce memory and energy usage.",
                file: filePath,
                line: loc.line,
                column: loc.column,
                severity: .warning,
                energyImpact: .medium
            ))
        }
    }
}
