//
//  SyntheticHarness.swift
//  NestedSubviewsBenchmark
//
//  Wrapper that switches between the two style implementations of an
//  identical 8-subview synthetic surface and owns the parent-tick state
//  the scenario mutates.
//
//  The "tick" we are interested in is a parent `@State` mutation that no
//  tracked subview reads. We OWN that state on the harness and pass the
//  current value down to the implementation under test (which displays
//  it once for visibility — that one display point is part of the parent
//  body, not the subviews).
//

import SwiftUI

struct SyntheticHarness: View {
    let style: SubviewStyle

    @State private var parentTick: Int = 0

    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            content
                .counterOverlay() // overlays only the content area; keeps the controls strip clear
        }
        .navigationTitle("Synthetic — \(style.displayName)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                parentTick &+= 1
            } label: {
                Label("Tick", systemImage: "bolt.fill")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("SyntheticTick")

            Text("ticks: \(parentTick)")
                .font(.callout.monospaced())
                .accessibilityIdentifier("ParentTickValue")

            Spacer()
            Text(style.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var content: some View {
        switch style {
        case .viewBuilder:  SyntheticViewBuilder(parentTick: parentTick)
        case .nestedStruct: SyntheticNestedStruct(parentTick: parentTick)
        }
    }
}
