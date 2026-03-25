import SwiftSyntax

public protocol GreenSwiftRule: Sendable {
    var identifier: String { get }
    var description: String { get }
    var energyImpact: EnergyImpact { get }
    func validate(sourceFile: SourceFileSyntax, filePath: String, source: String) -> [Violation]
}
