//
//  PerformanceUITests.swift
//  NestedSubviewsBenchmarkUITests
//
//  XCTest performance tests using XCTClockMetric / XCTCPUMetric /
//  XCTMemoryMetric. Each measure block exercises the same scenario the
//  body-count tests drive, but the metric is wall-clock + CPU + memory
//  rather than body-execution counts. Together they triangulate the cost.
//

import XCTest

final class PerformanceUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private var defaultMetrics: [XCTMetric] {
        [XCTClockMetric(), XCTCPUMetric(), XCTMemoryMetric()]
    }

    private var measureOptions: XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        return options
    }

    // MARK: - Synthetic

    func test_perf_synthetic_unrelatedTick_viewBuilder() {
        measureSyntheticTick(style: .viewBuilder)
    }

    func test_perf_synthetic_unrelatedTick_nestedStruct() {
        measureSyntheticTick(style: .nestedStruct)
    }

    private func measureSyntheticTick(style: Style) {
        let app = BenchmarkSupport.launch(style: style, surface: .synthetic)
        let tick = app.buttons["SyntheticTick"]
        XCTAssertTrue(tick.waitForExistence(timeout: 5))

        measure(metrics: defaultMetrics, options: measureOptions) {
            for _ in 0..<25 { tick.tap() }
        }
    }

    // MARK: - Dashboard

    func test_perf_dashboard_unrelatedTick_viewBuilder() {
        measureDashboardButton(style: .viewBuilder, button: "DashboardTickParent", count: 25)
    }

    func test_perf_dashboard_unrelatedTick_nestedStruct() {
        measureDashboardButton(style: .nestedStruct, button: "DashboardTickParent", count: 25)
    }

    func test_perf_dashboard_scroll_viewBuilder() {
        measureDashboardScroll(style: .viewBuilder)
    }

    func test_perf_dashboard_scroll_nestedStruct() {
        measureDashboardScroll(style: .nestedStruct)
    }

    private func measureDashboardButton(style: Style, button id: String, count: Int) {
        let app = BenchmarkSupport.launch(style: style, surface: .dashboard)
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 5))

        measure(metrics: defaultMetrics, options: measureOptions) {
            for _ in 0..<count { button.tap() }
        }
    }

    private func measureDashboardScroll(style: Style) {
        let app = BenchmarkSupport.launch(style: style, surface: .dashboard)
        XCTAssertTrue(app.buttons["DashboardTickParent"].waitForExistence(timeout: 5))

        measure(metrics: defaultMetrics, options: measureOptions) {
            for _ in 0..<10 { app.swipeUp(velocity: .fast) }
        }
    }
}
