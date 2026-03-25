import Foundation

public struct Violation: Sendable {
    public let rule: String
    public let message: String
    public let file: String
    public let line: Int
    public let column: Int
    public let severity: Severity
    public let energyImpact: EnergyImpact

    public init(
        rule: String,
        message: String,
        file: String,
        line: Int,
        column: Int,
        severity: Severity,
        energyImpact: EnergyImpact
    ) {
        self.rule = rule
        self.message = message
        self.file = file
        self.line = line
        self.column = column
        self.severity = severity
        self.energyImpact = energyImpact
    }
}

public enum Severity: String, Sendable {
    case warning
    case error
}

public enum EnergyImpact: Int, Sendable, Comparable {
    case low = 1
    case medium = 2
    case high = 3
    case critical = 4

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
