//
//  CounterOverlay.swift
//  NestedSubviewsBenchmark
//
//  Live overlay that surfaces per-view body counts during interactive demos
//  and exposes a hidden Text element XCUITests can read to capture results.
//
//  Counters are stored in BodyCounter (non-observable) so increments do not
//  trigger re-renders. The overlay refreshes itself on a timer for human
//  observers AND on an explicit `refreshNonce` input that XCUITests bump
//  before reading the snapshot — a deterministic synchronisation point that
//  is robust to background timer scheduling under test load.
//

import Combine
import SwiftUI

struct CounterOverlay: View {
    /// Identifier the XCUITest harness queries to read the current snapshot.
    static let exportAccessibilityID = "BenchmarkCounters"

    /// Bumped externally (by the harness's "Refresh" button) to force this
    /// overlay's body to re-evaluate, which re-renders the hidden Text and
    /// captures the latest counter values into the accessibility tree.
    let refreshNonce: Int

    @State private var snapshotTrigger: Date = .init()
    @State private var isCollapsed: Bool = false
    @State private var localNonce: Int = 0

    private let timer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        let counts = BodyCounter.shared.snapshot()
        let json = BodyCounter.shared.snapshotJSON()
        let _ = (snapshotTrigger, refreshNonce, localNonce) // ensure body depends on every refresh source

        VStack(alignment: .leading, spacing: 6) {
            header
            if !isCollapsed {
                content(counts: counts)
            }
        }
        .padding(10)
        .background(.thinMaterial, in: .rect(cornerRadius: 10))
        // Cap the overall width so the overlay does NOT stretch across the
        // screen and steal hits from the surface controls underneath.
        .frame(maxWidth: 280, alignment: .trailing)
        .padding(8)
        .onReceive(timer) { date in snapshotTrigger = date }
        .background {
            // Hidden, machine-readable export. Always present, regardless
            // of collapsed state, so tests do not need to expand the UI.
            // We expose the JSON via accessibilityLabel so XCUITest reads
            // it via `.label`, and we keep the Text content non-empty to
            // ensure the element registers in the accessibility tree.
            Text(verbatim: "counters")
                .accessibilityLabel(json)
                .accessibilityIdentifier(Self.exportAccessibilityID)
                .opacity(0)
                .frame(width: 1, height: 1)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("Counters")
                .font(.caption.bold())
            Button {
                localNonce &+= 1
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath")
            }
            .accessibilityIdentifier("RefreshSnapshot")
            .buttonStyle(.borderless)

            Button {
                BodyCounter.shared.reset()
                localNonce &+= 1
            } label: {
                Image(systemName: "arrow.counterclockwise.circle")
            }
            .accessibilityIdentifier("ResetCounters")
            .buttonStyle(.borderless)

            Button {
                isCollapsed.toggle()
            } label: {
                Image(systemName: isCollapsed ? "chevron.up.circle" : "chevron.down.circle")
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("ToggleCounters")
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func content(counts: [String: Int]) -> some View {
        let sorted = counts.sorted { $0.key < $1.key }
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(sorted, id: \.key) { entry in
                HStack {
                    Text(entry.key)
                        .font(.caption.monospaced())
                    Spacer(minLength: 12)
                    Text("\(entry.value)")
                        .font(.caption.monospaced().bold())
                }
            }
            HStack {
                Spacer()
                Text("total: \(counts.values.reduce(0, +))")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: 260)
    }
}

extension View {
    /// Convenience for attaching the counter overlay to any benchmark surface.
    /// `refreshNonce` lets the host bump a value to deterministically force
    /// the overlay's body to re-run (and the hidden snapshot Text to refresh)
    /// before XCUITests read it.
    func counterOverlay(refreshNonce: Int = 0) -> some View {
        overlay(alignment: .topTrailing) { CounterOverlay(refreshNonce: refreshNonce) }
    }
}
