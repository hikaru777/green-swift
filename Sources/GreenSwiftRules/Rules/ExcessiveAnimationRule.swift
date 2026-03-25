import SwiftSyntax

public struct ExcessiveAnimationRule: GreenSwiftRule {
    public let identifier = "excessive_animation"
    public let description = "Detects animations without UIAccessibility.isReduceMotionEnabled check"
    public let energyImpact = EnergyImpact.medium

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

    private var animationPositions: [AbsolutePosition] = []
    private var hasReduceMotionCheck = false

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let text = node.calledExpression.trimmedDescription

        if text.contains("UIView.animate") ||
           text == "withAnimation" ||
           text.contains(".addAnimation") {
            animationPositions.append(node.positionAfterSkippingLeadingTrivia)
        }

        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.declName.baseName.text
        if name == "isReduceMotionEnabled" || name == "accessibilityReduceMotion" {
            hasReduceMotionCheck = true
        }
        return .visitChildren
    }

    func finalize() {
        guard !hasReduceMotionCheck else { return }
        for pos in animationPositions {
            let loc = converter.location(for: pos)
            violations.append(Violation(
                rule: "excessive_animation",
                message: "Animation without checking isReduceMotionEnabled. Wastes energy for users who prefer reduced motion.",
                file: filePath,
                line: loc.line,
                column: loc.column,
                severity: .warning,
                energyImpact: .medium
            ))
        }
    }
}
