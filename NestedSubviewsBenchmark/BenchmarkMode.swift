//
//  BenchmarkMode.swift
//  NestedSubviewsBenchmark
//
//  Defines the two implementation styles being compared and the surface
//  on which they are exercised. Both can be selected interactively from
//  the root picker or non-interactively via launch arguments so XCUITests
//  and XCTest performance tests can drive specific combinations.
//

import Foundation

enum SubviewStyle: String, CaseIterable, Identifiable, Hashable {
    case viewBuilder
    case nestedStruct

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .viewBuilder: "@ViewBuilder"
        case .nestedStruct: "Nested Struct"
        }
    }
}

enum BenchmarkSurface: String, CaseIterable, Identifiable, Hashable {
    case synthetic
    case dashboard

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .synthetic: "Synthetic A/B"
        case .dashboard: "Account Dashboard"
        }
    }
}

enum BenchmarkScenario: String, CaseIterable, Identifiable, Hashable {
    case unrelatedTick = "unrelated-tick"
    case targetedState = "targeted-state"
    case liveTicker = "live-ticker"
    case scroll
    case navigate

    var id: String { rawValue }
}

struct BenchmarkLaunchOptions {
    var style: SubviewStyle?
    var surface: BenchmarkSurface?
    var scenario: BenchmarkScenario?
    /// When true, RootView skips the picker entirely and goes straight to
    /// the configured surface so tests have a deterministic starting point.
    var skipPicker: Bool

    static func parse(_ arguments: [String]) -> BenchmarkLaunchOptions {
        func value(after flag: String) -> String? {
            guard let idx = arguments.firstIndex(of: flag),
                  idx + 1 < arguments.count else { return nil }
            return arguments[idx + 1]
        }

        let style = value(after: "-style").flatMap { SubviewStyle(rawValue: $0) }
        let surface = value(after: "-surface").flatMap { BenchmarkSurface(rawValue: $0) }
        let scenario = value(after: "-scenario").flatMap { BenchmarkScenario(rawValue: $0) }
        let skip = arguments.contains("-skipPicker")

        return BenchmarkLaunchOptions(
            style: style,
            surface: surface,
            scenario: scenario,
            skipPicker: skip
        )
    }
}
