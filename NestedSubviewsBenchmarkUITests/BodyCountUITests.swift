//
//  BodyCountUITests.swift
//  NestedSubviewsBenchmarkUITests
//
//  One test per (scenario, style) pair. Each test launches the app
//  pre-configured for the surface, drives a fixed number of interactions,
//  reads the body-counter snapshot off the screen, and appends a
//  BenchmarkResult to results.json.
//

import XCTest

final class BodyCountUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Synthetic A/B (canonical "parent ticks unrelated state")

    func test_synthetic_unrelatedTick_viewBuilder() {
        runSyntheticUnrelatedTick(style: .viewBuilder)
    }

    func test_synthetic_unrelatedTick_nestedStruct() {
        runSyntheticUnrelatedTick(style: .nestedStruct)
    }

    private func runSyntheticUnrelatedTick(style: Style) {
        let app = BenchmarkSupport.launch(style: style, surface: .synthetic)
        let tick = app.buttons["SyntheticTick"]
        XCTAssertTrue(tick.waitForExistence(timeout: 5))

        BenchmarkSupport.resetCounters(app)
        let iterations = 50
        BenchmarkSupport.tapRepeatedly(tick, times: iterations)

        // Diagnostic: confirm the model actually saw the taps. Attach
        // the on-screen ticker label so it survives into the xcresult.
        let parentTickElement = app.staticTexts["ParentTickValue"]
        let observedLabel: String
        if parentTickElement.waitForExistence(timeout: 2) {
            observedLabel = parentTickElement.label
        } else {
            observedLabel = "<missing>"
        }
        let diagAttachment = XCTAttachment(string: "ParentTickValue label: \(observedLabel)")
        diagAttachment.name = "diag-\(style.rawValue)-parentTick.txt"
        diagAttachment.lifetime = .keepAlways
        add(diagAttachment)

        let reading = BenchmarkSupport.readCounters(app)
        BenchmarkSupport.attach(BenchmarkResult(
            style: style.rawValue,
            surface: Surface.synthetic.rawValue,
            scenario: Scenario.unrelatedTick.rawValue,
            iterations: iterations,
            elapsed_ms: reading.elapsed_ms,
            total_body_runs: reading.total,
            counts: reading.counts
        ), to: self)
    }

    // MARK: - Dashboard scenarios

    func test_dashboard_unrelatedTick_viewBuilder() {
        runDashboardScenario(style: .viewBuilder, scenario: .unrelatedTick, button: "DashboardTickParent", iterations: 30)
    }

    func test_dashboard_unrelatedTick_nestedStruct() {
        runDashboardScenario(style: .nestedStruct, scenario: .unrelatedTick, button: "DashboardTickParent", iterations: 30)
    }

    func test_dashboard_targetedState_viewBuilder() {
        runDashboardScenario(style: .viewBuilder, scenario: .targetedState, button: "DashboardRefreshBalance", iterations: 30)
    }

    func test_dashboard_targetedState_nestedStruct() {
        runDashboardScenario(style: .nestedStruct, scenario: .targetedState, button: "DashboardRefreshBalance", iterations: 30)
    }

    func test_dashboard_liveTicker_viewBuilder() {
        runDashboardLiveTicker(style: .viewBuilder)
    }

    func test_dashboard_liveTicker_nestedStruct() {
        runDashboardLiveTicker(style: .nestedStruct)
    }

    func test_dashboard_scroll_viewBuilder() {
        runDashboardScroll(style: .viewBuilder)
    }

    func test_dashboard_scroll_nestedStruct() {
        runDashboardScroll(style: .nestedStruct)
    }

    func test_dashboard_navigate_viewBuilder() {
        runDashboardNavigate(style: .viewBuilder)
    }

    func test_dashboard_navigate_nestedStruct() {
        runDashboardNavigate(style: .nestedStruct)
    }

    // MARK: - Helpers

    private func runDashboardScenario(style: Style, scenario: Scenario, button id: String, iterations: Int) {
        let app = BenchmarkSupport.launch(style: style, surface: .dashboard)
        let tickButton = app.buttons[id]
        XCTAssertTrue(tickButton.waitForExistence(timeout: 5))

        BenchmarkSupport.resetCounters(app)
        BenchmarkSupport.tapRepeatedly(tickButton, times: iterations)

        let reading = BenchmarkSupport.readCounters(app)
        BenchmarkSupport.attach(BenchmarkResult(
            style: style.rawValue,
            surface: Surface.dashboard.rawValue,
            scenario: scenario.rawValue,
            iterations: iterations,
            elapsed_ms: reading.elapsed_ms,
            total_body_runs: reading.total,
            counts: reading.counts
        ), to: self)
    }

    private func runDashboardLiveTicker(style: Style) {
        let app = BenchmarkSupport.launch(style: style, surface: .dashboard, scenario: .liveTicker)
        let stop = app.buttons["DashboardStopTicker"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))

        BenchmarkSupport.resetCounters(app)
        // Let the 60fps ticker run for a fixed window.
        Thread.sleep(forTimeInterval: 3.0)
        stop.tap()

        let reading = BenchmarkSupport.readCounters(app)
        BenchmarkSupport.attach(BenchmarkResult(
            style: style.rawValue,
            surface: Surface.dashboard.rawValue,
            scenario: Scenario.liveTicker.rawValue,
            iterations: 0,
            elapsed_ms: reading.elapsed_ms,
            total_body_runs: reading.total,
            counts: reading.counts
        ), to: self)
    }

    private func runDashboardScroll(style: Style) {
        let app = BenchmarkSupport.launch(style: style, surface: .dashboard)
        XCTAssertTrue(app.buttons["DashboardTickParent"].waitForExistence(timeout: 5))

        BenchmarkSupport.resetCounters(app)
        let iterations = 20
        for _ in 0..<iterations {
            app.swipeUp(velocity: .fast)
        }

        let reading = BenchmarkSupport.readCounters(app)
        BenchmarkSupport.attach(BenchmarkResult(
            style: style.rawValue,
            surface: Surface.dashboard.rawValue,
            scenario: Scenario.scroll.rawValue,
            iterations: iterations,
            elapsed_ms: reading.elapsed_ms,
            total_body_runs: reading.total,
            counts: reading.counts
        ), to: self)
    }

    private func runDashboardNavigate(style: Style) {
        let app = BenchmarkSupport.launch(style: style, surface: .dashboard)
        XCTAssertTrue(app.buttons["DashboardTickParent"].waitForExistence(timeout: 5))

        BenchmarkSupport.resetCounters(app)
        let iterations = 8
        for _ in 0..<iterations {
            let firstRow = app.scrollViews.firstMatch.buttons.element(boundBy: 0)
            if firstRow.waitForExistence(timeout: 2) {
                firstRow.tap()
            } else {
                break
            }
            let detail = app.otherElements["TransactionDetailRoot"]
            _ = detail.waitForExistence(timeout: 2)
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        let reading = BenchmarkSupport.readCounters(app)
        BenchmarkSupport.attach(BenchmarkResult(
            style: style.rawValue,
            surface: Surface.dashboard.rawValue,
            scenario: Scenario.navigate.rawValue,
            iterations: iterations,
            elapsed_ms: reading.elapsed_ms,
            total_body_runs: reading.total,
            counts: reading.counts
        ), to: self)
    }
}
