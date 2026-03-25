# GreenSwift

A static analysis tool that detects energy-inefficient patterns in Swift code. Built with SwiftSyntax for AST-level accuracy.

## Why

Mobile apps account for significant battery drain. Most energy waste comes from a handful of anti-patterns — always-on GPS, high-frequency timers, leaked subscriptions, screen wakelocks. GreenSwift catches these at build time, before they reach production.

Targeting EU CSRD Scope 3 compliance and Apple's increasing focus on energy efficiency metrics.

## Rules (8 built-in)

| Rule | Severity | Energy Impact | What it detects |
|------|----------|---------------|-----------------|
| `high_frequency_timer` | warning | high | `Timer` with interval < 0.1s |
| `always_on_gps` | error | critical | `kCLLocationAccuracyBest` + background location |
| `unbounded_background_network` | warning | high | `beginBackgroundTask` without `BGTaskScheduler` |
| `inefficient_image_decoding` | warning | medium | 5+ `UIImage(named:)` without downsampling |
| `excessive_animation` | warning | medium | Animation without `isReduceMotionEnabled` check |
| `core_data_batch_fetch` | warning | medium | `NSFetchRequest` without `fetchBatchSize` |
| `combine_leak` | warning | high | `.sink()` without `.store(in:)` or `.cancel()` |
| `wakelock` | error | critical | `isIdleTimerDisabled = true` without re-enabling |

## Installation

### Swift Package Manager

```swift
.package(url: "https://github.com/hikaru777/green-swift.git", from: "0.3.0")
```

### Build from source

```bash
git clone https://github.com/hikaru777/green-swift.git
cd green-swift
swift build -c release
cp .build/release/green-swift /usr/local/bin/
```

## Usage

### CLI

```bash
# Analyze a single file
green-swift Sources/MyApp/ViewController.swift

# Analyze a directory
green-swift Sources/

# CI/CD: fail if score is below threshold
green-swift Sources/ --threshold 70

# JSON output for CI integration
green-swift Sources/ --format json

# Specify config file
green-swift Sources/ --config .greenswift.yml
```

### Output

```
===================================
  Energy Score: C (60/100) — 4 issue(s) found
===================================

[WARN] ViewController.swift:12:9
   [high_frequency_timer] Timer interval 0.01s is below 0.1s. Consider a longer interval.
   Energy Impact: high

[ERROR] LocationService.swift:8:9
   [always_on_gps] kCLLocationAccuracyBest with background updates causes continuous GPS.
   Energy Impact: critical
```

### SwiftLint (regex layer)

For teams already using SwiftLint, a regex-based config is included:

```bash
swiftlint lint --config .swiftlint-greenswift.yml
```

## Configuration

Create `.greenswift.yml` in your project root:

```yaml
# Rules to disable
disabled_rules:
  - excessive_animation
  - inefficient_image_decoding

# Minimum score threshold (CI fails below this)
threshold: 70

# Paths to exclude
exclude:
  - Generated/
  - Pods/
  - Carthage/
```

See `.greenswift.example.yml` for a full template.

## Inline Disable

Suppress specific violations with comments:

```swift
// greenswift:disable:next high_frequency_timer
Timer.scheduledTimer(timeInterval: 0.01, ...)  // No warning

UIApplication.shared.isIdleTimerDisabled = true  // greenswift:disable:this wakelock

// greenswift:disable all  — disables all rules for the entire file
```

## Scoring

- Start at 100 points
- Each violation deducts `energyImpact.rawValue * 10` points
  - low: -10, medium: -20, high: -30, critical: -40
- Grades: A (90+), B+ (80-89), B (70-79), C (60-69), D (40-59), F (<40)

## CI/CD Integration

### GitHub Actions

```yaml
- name: Energy Analysis
  run: |
    swift build -c release
    .build/release/green-swift Sources/ --threshold 70 --format json
```

## Architecture

```
Sources/
├── GreenSwiftRules/          # Library — importable by other tools
│   ├── Models/
│   │   ├── Violation.swift
│   │   ├── EnergyScore.swift
│   │   └── Configuration.swift
│   ├── Rules/
│   │   ├── Rule.swift        # GreenSwiftRule protocol
│   │   ├── HighFrequencyTimerRule.swift
│   │   ├── AlwaysOnGPSRule.swift
│   │   └── ...
│   ├── InlineDisableFilter.swift
│   └── GreenSwiftAnalyzer.swift
└── green-swift/              # CLI executable
    └── GreenSwiftCLI.swift
```

## Requirements

- Swift 6.0+
- macOS 14+

## License

MIT
