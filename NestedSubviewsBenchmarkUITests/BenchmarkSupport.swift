//
//  BenchmarkSupport.swift
//  NestedSubviewsBenchmarkUITests
//
//  Helpers shared by every body-count UI test:
//   - launching the app pre-configured for a (style, surface, scenario)
//   - reading the JSON snapshot the in-app counter overlay exposes
//   - writing a single results.json file that the proposal scripts read
//

import XCTest

enum Style: String { case viewBuilder, nestedStruct }
enum Surface: String { case synthetic, dashboard }
enum Scenario: String {
    case unrelatedTick = "unrelated-tick"
    case targetedState = "targeted-state"
    case liveTicker = "live-ticker"
    case scroll, navigate
}

struct CounterReading: Codable {
    var elapsed_ms: Int
    var counts: [String: Int]
    var total: Int { counts.values.reduce(0, +) }
}

struct BenchmarkResult: Codable {
    var style: String
    var surface: String
    var scenario: String
    var iterations: Int
    var elapsed_ms: Int
    var total_body_runs: Int
    var counts: [String: Int]
}

enum BenchmarkSupport {
    static func launch(style: Style, surface: Surface, scenario: Scenario? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        var args = [
            "-style", style.rawValue,
            "-surface", surface.rawValue,
            "-skipPicker"
        ]
        if let scenario {
            args.append(contentsOf: ["-scenario", scenario.rawValue])
        }
        app.launchArguments.append(contentsOf: args)
        app.launch()
        return app
    }

    /// The in-app overlay exports a hidden element whose accessibility
    /// label is the JSON snapshot of the counter dictionary. Before
    /// reading we deterministically force a refresh by tapping the
    /// "Refresh snapshot" button on the surface. That guarantees the
    /// overlay's body re-runs and re-renders the snapshot label off the
    /// current counter dictionary, avoiding any 250 ms timer race that
    /// would otherwise leave us reading a stale value.
    static func readCounters(_ app: XCUIApplication, timeout: TimeInterval = 5) -> CounterReading {
        let refresh = app.buttons["RefreshSnapshot"]
        if refresh.waitForExistence(timeout: timeout) {
            refresh.tap()
        }
        let element = app.staticTexts["BenchmarkCounters"]
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Counter export element not found")
        let label = element.label
        guard let data = label.data(using: .utf8),
              let reading = try? JSONDecoder().decode(CounterReading.self, from: data) else {
            XCTFail("Could not decode counter snapshot: \(label)")
            return CounterReading(elapsed_ms: 0, counts: [:])
        }
        return reading
    }

    static func resetCounters(_ app: XCUIApplication) {
        // Always go through the overlay's reset button — it's anchored
        // at top-trailing and never goes off-screen, unlike the optional
        // in-surface "Reset counts" button on the dashboard.
        let overlayReset = app.buttons["ResetCounters"]
        XCTAssertTrue(overlayReset.waitForExistence(timeout: 5), "Overlay reset button missing")
        overlayReset.tap()
    }

    /// Tap the same button repeatedly with enough breathing room between
    /// taps that the simulator does not coalesce them. The XCUITest
    /// `.tap()` API returns as soon as the synthesised press is queued,
    /// not when SwiftUI has finished its update; a 50 ms pause keeps the
    /// run loop moving so each tap drives an independent body cycle.
    static func tapRepeatedly(_ button: XCUIElement, times: Int, delay: UInt32 = 50_000) {
        for _ in 0..<times {
            button.tap()
            usleep(delay)
        }
    }

    /// Attach a single BenchmarkResult to the running test as an
    /// XCTAttachment. The `tools/extract_results.py` script walks the
    /// `.xcresult` bundle and assembles them into Results/results.json.
    static func attach(_ result: BenchmarkResult, to test: XCTestCase) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(result) else { return }
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = "benchmark-\(result.style)-\(result.surface)-\(result.scenario).json"
        attachment.lifetime = .keepAlways
        test.add(attachment)
    }
}
