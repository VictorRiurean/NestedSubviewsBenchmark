//
//  RootView.swift
//  NestedSubviewsBenchmark
//
//  Top-level container that either presents the interactive picker or
//  jumps directly to a configured benchmark surface based on launch
//  arguments supplied by XCUITests / XCTest performance tests.
//

import SwiftUI

struct RootView: View {
    @State private var selectedStyle: SubviewStyle = .viewBuilder
    @State private var selectedSurface: BenchmarkSurface = .dashboard

    let options: BenchmarkLaunchOptions

    init(options: BenchmarkLaunchOptions = .parse(ProcessInfo.processInfo.arguments)) {
        self.options = options
        if let s = options.style { _selectedStyle = State(initialValue: s) }
        if let s = options.surface { _selectedSurface = State(initialValue: s) }
    }

    var body: some View {
        Group {
            if options.skipPicker {
                surface
            } else {
                NavigationStack { picker }
            }
        }
        .onAppear {
            BodyCounter.shared.reset()
        }
    }

    @ViewBuilder
    private var surface: some View {
        switch selectedSurface {
        case .synthetic:
            SyntheticHarness(style: selectedStyle)
        case .dashboard:
            DashboardHarness(style: selectedStyle, scenario: options.scenario)
        }
    }

    private var picker: some View {
        Form {
            Section("Style") {
                Picker("Subview style", selection: $selectedStyle) {
                    ForEach(SubviewStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("StylePicker")
            }
            Section("Surface") {
                Picker("Benchmark surface", selection: $selectedSurface) {
                    ForEach(BenchmarkSurface.allCases) { surface in
                        Text(surface.displayName).tag(surface)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("SurfacePicker")
            }
            Section {
                NavigationLink {
                    surface
                } label: {
                    Label("Run benchmark", systemImage: "play.fill")
                }
                .accessibilityIdentifier("StartBenchmark")
            }
            Section("How to read this") {
                Text("""
                The body-counter overlay records how many times each \
                tracked subview's body executes. The smaller the better. \
                Drive a scenario from the surface and compare totals across \
                the two styles for the same number of interactions.
                """)
                .font(.callout)
                .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nested Subviews Benchmark")
    }
}

#Preview {
    RootView(options: BenchmarkLaunchOptions(style: nil, surface: nil, scenario: nil, skipPicker: false))
}
