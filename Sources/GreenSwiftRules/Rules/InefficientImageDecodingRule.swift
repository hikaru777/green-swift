import SwiftSyntax

public struct InefficientImageDecodingRule: GreenSwiftRule {
    public let identifier = "inefficient_image_decoding"
    public let description = "Detects heavy UIImage(named:) usage without downsampling"
    public let energyImpact = EnergyImpact.medium

    public init() {}

    private let threshold = 5

    public func validate(sourceFile: SourceFileSyntax, filePath: String, source: String) -> [Violation] {
        let visitor = Visitor(filePath: filePath, converter: SourceLocationConverter(fileName: filePath, tree: sourceFile))
        visitor.walk(sourceFile)
        visitor.finalize(threshold: threshold)
        return visitor.violations
    }
}

private final class Visitor: SyntaxVisitor {
    let filePath: String
    let converter: SourceLocationConverter
    var violations: [Violation] = []

    private var uiImageNamedPositions: [AbsolutePosition] = []
    private var hasDownsampling = false

    init(filePath: String, converter: SourceLocationConverter) {
        self.filePath = filePath
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let text = node.calledExpression.trimmedDescription

        if text == "UIImage" {
            if node.arguments.first?.label?.text == "named" {
                uiImageNamedPositions.append(node.positionAfterSkippingLeadingTrivia)
            }
        }

        if text.contains("downsample") ||
           text.contains("prepareThumbnail") ||
           text.contains("preparingThumbnail") ||
           text.contains("CGImageSourceCreateThumbnailAtIndex") {
            hasDownsampling = true
        }

        return .visitChildren
    }

    func finalize(threshold: Int) {
        guard uiImageNamedPositions.count >= threshold, !hasDownsampling else { return }
        if let firstPos = uiImageNamedPositions.first {
            let loc = converter.location(for: firstPos)
            violations.append(Violation(
                rule: "inefficient_image_decoding",
                message: "UIImage(named:) used \(uiImageNamedPositions.count) times without downsampling. Use ImageIO or prepareThumbnail for large images.",
                file: filePath,
                line: loc.line,
                column: loc.column,
                severity: .warning,
                energyImpact: .medium
            ))
        }
    }
}
