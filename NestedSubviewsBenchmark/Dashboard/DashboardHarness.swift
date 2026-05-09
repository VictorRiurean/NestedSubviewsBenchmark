//
//  DashboardHarness.swift
//  NestedSubviewsBenchmark
//
//  Wrapper that hosts one of the two account-dashboard implementations,
//  exposes scenario controls via accessibility identifiers, and applies
//  the body-counter overlay. All scenarios mutate the shared AccountModel
//  so both implementations exercise the exact same data path.
//

import SwiftUI

struct DashboardHarness: View {
    let style: SubviewStyle
    let scenario: BenchmarkScenario?

    @State private var model = AccountModel()
    @State private var navigationPath = NavigationPath()

    var body: some View {
        NavigationStack(path: $navigationPath) {
            VStack(spacing: 0) {
                controls
                Divider()
                content
                    .counterOverlay() // overlays only the content area; keeps the controls strip clear
            }
            .navigationTitle("Dashboard — \(style.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Transaction.self) { tx in
                TransactionDetailView(transaction: tx, style: style)
            }
        }
        .onAppear {
            BodyCounter.shared.reset()
            if scenario == .liveTicker { model.startLiveTicker() }
        }
        .onDisappear {
            model.stopLiveTicker()
        }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button("Tick") { model.tickParent() }
                .accessibilityIdentifier("DashboardTickParent")
            Button("Balance") { model.refreshBalance() }
                .accessibilityIdentifier("DashboardRefreshBalance")
            Button("Start") { model.startLiveTicker() }
                .accessibilityIdentifier("DashboardStartTicker")
            Button("Stop") { model.stopLiveTicker() }
                .accessibilityIdentifier("DashboardStopTicker")
        }
        .buttonStyle(.bordered)
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var content: some View {
        switch style {
        case .viewBuilder:  ViewBuilderDashboard(model: model)
        case .nestedStruct: NestedStructDashboard(model: model)
        }
    }
}
