import Foundation
import Testing
import SwiftParser
@testable import GreenSwiftRules

@Suite struct HighFrequencyTimerRuleTests {
    let rule = HighFrequencyTimerRule()

    @Test func detectsHighFrequencyTimer() {
        let source = """
        import UIKit
        class MyVC: UIViewController {
            func start() {
                Timer.scheduledTimer(timeInterval: 0.01, target: self, selector: #selector(update), userInfo: nil, repeats: true)
            }
        }
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.count == 1)
        #expect(violations.first?.rule == "high_frequency_timer")
        #expect(violations.first?.energyImpact == .high)
    }

    @Test func allowsNormalTimer() {
        let source = """
        Timer.scheduledTimer(timeInterval: 1.0, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.isEmpty)
    }

    @Test func allowsBorderlineTimer() {
        let source = """
        Timer.scheduledTimer(timeInterval: 0.1, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.isEmpty)
    }
}

@Suite struct AlwaysOnGPSRuleTests {
    let rule = AlwaysOnGPSRule()

    @Test func detectsAlwaysOnGPS() {
        let source = """
        import CoreLocation
        class LocationService {
            let manager = CLLocationManager()
            func start() {
                manager.desiredAccuracy = kCLLocationAccuracyBest
                manager.allowsBackgroundLocationUpdates = true
                manager.startUpdatingLocation()
            }
        }
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.count == 1)
        #expect(violations.first?.energyImpact == .critical)
    }

    @Test func allowsAccuracyBestWithoutBackground() {
        let source = """
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.startUpdatingLocation()
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.isEmpty)
    }
}

@Suite struct ExcessiveAnimationRuleTests {
    let rule = ExcessiveAnimationRule()

    @Test func detectsAnimationWithoutReduceMotion() {
        let source = """
        UIView.animate(withDuration: 0.3) {
            self.view.alpha = 0
        }
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.count == 1)
        #expect(violations.first?.rule == "excessive_animation")
    }

    @Test func allowsAnimationWithReduceMotionCheck() {
        let source = """
        if !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.3) {
                self.view.alpha = 0
            }
        }
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.isEmpty)
    }
}

@Suite struct CoreDataBatchFetchRuleTests {
    let rule = CoreDataBatchFetchRule()

    @Test func detectsFetchWithoutBatchSize() {
        let source = """
        let request = NSFetchRequest<NSManagedObject>(entityName: "User")
        let results = try context.fetch(request)
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.count == 1)
        #expect(violations.first?.rule == "core_data_batch_fetch")
    }

    @Test func allowsFetchWithBatchSize() {
        let source = """
        let request = NSFetchRequest<NSManagedObject>(entityName: "User")
        request.fetchBatchSize = 20
        let results = try context.fetch(request)
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.isEmpty)
    }
}

@Suite struct CombineLeakRuleTests {
    let rule = CombineLeakRule()

    @Test func detectsSinkWithoutStore() {
        let source = """
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .sink { _ in print("changed") }
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.count == 1)
        #expect(violations.first?.rule == "combine_leak")
    }

    @Test func allowsSinkWithStore() {
        let source = """
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .sink { _ in print("changed") }
            .store(in: &cancellables)
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.isEmpty)
    }
}

@Suite struct WakelockRuleTests {
    let rule = WakelockRule()

    @Test func detectsWakelockWithoutReset() {
        let source = """
        UIApplication.shared.isIdleTimerDisabled = true
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.count == 1)
        #expect(violations.first?.rule == "wakelock")
        #expect(violations.first?.energyImpact == .critical)
    }

    @Test func allowsWakelockWithReset() {
        let source = """
        UIApplication.shared.isIdleTimerDisabled = true
        // ... later
        UIApplication.shared.isIdleTimerDisabled = false
        """
        let violations = validate(rule: rule, source: source)
        #expect(violations.isEmpty)
    }
}

@Suite struct EnergyScoreTests {
    @Test func perfectScore() {
        let score = EnergyScore(violations: [])
        #expect(score.score == 100)
        #expect(score.grade == "A")
    }

    @Test func scoreDegradesWithViolations() {
        let violations = [
            Violation(rule: "test", message: "test", file: "test.swift", line: 1, column: 1, severity: .warning, energyImpact: .high),
            Violation(rule: "test", message: "test", file: "test.swift", line: 2, column: 1, severity: .error, energyImpact: .critical),
        ]
        let score = EnergyScore(violations: violations)
        #expect(score.score == 30)
        #expect(score.grade == "F")
    }
}

@Suite struct InlineDisableTests {
    let rule = HighFrequencyTimerRule()

    @Test func disableNextSuppressesViolation() {
        let source = """
        // greenswift:disable:next high_frequency_timer
        Timer.scheduledTimer(timeInterval: 0.01, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        """
        let sourceFile = Parser.parse(source: source)
        let raw = rule.validate(sourceFile: sourceFile, filePath: "test.swift", source: source)
        let filtered = InlineDisableFilter.filter(raw, source: source)
        #expect(!raw.isEmpty)
        #expect(filtered.isEmpty)
    }

    @Test func disableAllSuppressesEverything() {
        let source = """
        // greenswift:disable all
        Timer.scheduledTimer(timeInterval: 0.01, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        """
        let sourceFile = Parser.parse(source: source)
        let raw = rule.validate(sourceFile: sourceFile, filePath: "test.swift", source: source)
        let filtered = InlineDisableFilter.filter(raw, source: source)
        #expect(filtered.isEmpty)
    }
}

@Suite struct ConfigurationTests {
    @Test func parsesYamlConfig() {
        let yaml = """
        disabled_rules:
          - always_on_gps
          - wakelock
        threshold: 70
        exclude:
          - Generated/
          - Pods/
        """
        let config = Configuration.parse(yaml: yaml)
        #expect(config.disabledRules == ["always_on_gps", "wakelock"])
        #expect(config.threshold == 70)
        #expect(config.excludePaths == ["Generated/", "Pods/"])
    }

    @Test func emptyConfigReturnsDefaults() {
        let config = Configuration.parse(yaml: "")
        #expect(config.disabledRules.isEmpty)
        #expect(config.threshold == 0)
        #expect(config.excludePaths.isEmpty)
    }

    @Test func analyzerRespectsDisabledRules() {
        let config = Configuration(disabledRules: ["high_frequency_timer"])
        let analyzer = GreenSwiftAnalyzer(configuration: config)
        let source = """
        Timer.scheduledTimer(timeInterval: 0.01, target: self, selector: #selector(update), userInfo: nil, repeats: true)
        """
        // Write temp file
        let tmpPath = NSTemporaryDirectory() + "greenswift_test_\(UUID().uuidString).swift"
        try! source.write(toFile: tmpPath, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(atPath: tmpPath) }

        let violations = try! analyzer.analyze(filePath: tmpPath)
        #expect(violations.isEmpty)
    }
}

// Helper
private func validate(rule: some GreenSwiftRule, source: String) -> [Violation] {
    let sourceFile = Parser.parse(source: source)
    return rule.validate(sourceFile: sourceFile, filePath: "test.swift", source: source)
}
