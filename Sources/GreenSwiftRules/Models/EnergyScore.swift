public struct EnergyScore: Sendable {
    public let score: Int
    public let grade: String
    public let violations: [Violation]
    public let summary: String

    public init(violations: [Violation]) {
        self.violations = violations
        let penalty = violations.reduce(0) { $0 + $1.energyImpact.rawValue * 10 }
        let rawScore = max(0, 100 - penalty)
        self.score = rawScore
        self.grade = switch rawScore {
        case 90...100: "A"
        case 80..<90: "B+"
        case 70..<80: "B"
        case 60..<70: "C"
        case 40..<60: "D"
        default: "F"
        }
        self.summary = "Energy Score: \(grade) (\(rawScore)/100) — \(violations.count) issue(s) found"
    }
}
