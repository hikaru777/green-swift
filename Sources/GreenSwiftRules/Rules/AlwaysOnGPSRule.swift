import SwiftSyntax

public struct AlwaysOnGPSRule: GreenSwiftRule {
    public let identifier = "always_on_gps"
    public let description = "Detects kCLLocationAccuracyBest combined with background location updates"
    public let energyImpact = EnergyImpact.critical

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

    private var accuracyBestPositions: [AbsolutePosition] = []
    private var hasBackgroundUpdates = false

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
        let text = node.trimmedDescription

        if text.contains("desiredAccuracy") && text.contains("kCLLocationAccuracyBest") {
            accuracyBestPositions.append(node.positionAfterSkippingLeadingTrivia)
        }

        if text.contains("allowsBackgroundLocationUpdates") && text.contains("true") {
            hasBackgroundUpdates = true
        }

        return .visitChildren
    }

    override func visit(_ node: InfixOperatorExprSyntax) -> SyntaxVisitorContinueKind {
        let text = node.trimmedDescription

        if text.contains("desiredAccuracy") && text.contains("kCLLocationAccuracyBest") {
            accuracyBestPositions.append(node.positionAfterSkippingLeadingTrivia)
        }

        if text.contains("allowsBackgroundLocationUpdates") && text.contains("true") {
            hasBackgroundUpdates = true
        }

        return .visitChildren
    }

    override func visitPost(_ node: SourceFileSyntax) {
        guard hasBackgroundUpdates else { return }
        for pos in accuracyBestPositions {
            let loc = converter.location(for: pos)
            violations.append(Violation(
                rule: "always_on_gps",
                message: "kCLLocationAccuracyBest with background updates causes continuous GPS. Use significantLocationChanges or lower accuracy.",
                file: filePath,
                line: loc.line,
                column: loc.column,
                severity: .error,
                energyImpact: .critical
            ))
        }
    }
}
