import SwiftSyntax

public struct CombineLeakRule: GreenSwiftRule {
    public let identifier = "combine_leak"
    public let description = "Detects Combine .sink() without .store(in:) or cancel, causing subscription leaks"
    public let energyImpact = EnergyImpact.high

    public init() {}

    public func validate(sourceFile: SourceFileSyntax, filePath: String, source: String) -> [Violation] {
        let visitor = CombineLeakVisitor(
            filePath: filePath,
            converter: SourceLocationConverter(fileName: filePath, tree: sourceFile)
        )
        visitor.walk(sourceFile)
        visitor.finalize()
        return visitor.violations
    }
}

private final class CombineLeakVisitor: SyntaxVisitor {
    let filePath: String
    let converter: SourceLocationConverter
    var violations: [Violation] = []

    private var sinkPositions: [AbsolutePosition] = []
    private var hasStoreOrCancel = false

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let text = node.calledExpression.trimmedDescription

        if text.hasSuffix(".sink") {
            sinkPositions.append(node.positionAfterSkippingLeadingTrivia)
        }

        if text.hasSuffix(".store") || text.hasSuffix(".cancel") {
            hasStoreOrCancel = true
        }

        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.declName.baseName.text
        if name == "store" || name == "cancel" {
            hasStoreOrCancel = true
        }
        return .visitChildren
    }

    func finalize() {
        guard !hasStoreOrCancel else { return }
        for pos in sinkPositions {
            let loc = converter.location(for: pos)
            violations.append(Violation(
                rule: "combine_leak",
                message: "Combine .sink() without .store(in:) or .cancel(). Leaked subscriptions keep running and waste energy.",
                file: filePath,
                line: loc.line,
                column: loc.column,
                severity: .warning,
                energyImpact: .high
            ))
        }
    }
}
