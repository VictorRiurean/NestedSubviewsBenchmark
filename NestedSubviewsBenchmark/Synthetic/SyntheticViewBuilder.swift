//
//  SyntheticViewBuilder.swift
//  NestedSubviewsBenchmark
//
//  @ViewBuilder-style implementation of the synthetic surface.
//
//  The eight subviews live as @ViewBuilder computed properties on the
//  parent (Subview1...Subview6) and as @ViewBuilder funcs taking
//  parameters (Subview7, Subview8) — both variants the user picked.
//
//  When `parentTick` changes, SwiftUI re-runs the parent body. Because
//  these subviews are inlined into the parent body, every one of them
//  re-runs along with it — even though none of them read `parentTick`.
//

import SwiftUI

struct SyntheticViewBuilder: View {
    let parentTick: Int
    private let label: String = "Synthetic"

    var body: some View {
        let _ = BodyCounter.shared.increment("Parent")

        VStack(spacing: 12) {
            Text("Parent ticks: \(parentTick)")
                .font(.callout.bold())

            ScrollView {
                VStack(spacing: 8) {
                    subview1
                    subview2
                    subview3
                    subview4
                    subview5
                    subview6
                    subview7(label)
                    subview8(label, index: 8)
                }
                .padding(.horizontal)
            }
        }
    }

    // MARK: - Computed @ViewBuilder properties

    @ViewBuilder
    private var subview1: some View {
        let _ = BodyCounter.shared.increment("Subview1")
        SyntheticRow(title: "Subview1", caption: "Computed @ViewBuilder property", systemImage: "1.circle")
    }

    @ViewBuilder
    private var subview2: some View {
        let _ = BodyCounter.shared.increment("Subview2")
        SyntheticRow(title: "Subview2", caption: "Computed @ViewBuilder property", systemImage: "2.circle")
    }

    @ViewBuilder
    private var subview3: some View {
        let _ = BodyCounter.shared.increment("Subview3")
        SyntheticRow(title: "Subview3", caption: "Computed @ViewBuilder property", systemImage: "3.circle")
    }

    @ViewBuilder
    private var subview4: some View {
        let _ = BodyCounter.shared.increment("Subview4")
        SyntheticRow(title: "Subview4", caption: "Computed @ViewBuilder property", systemImage: "4.circle")
    }

    @ViewBuilder
    private var subview5: some View {
        let _ = BodyCounter.shared.increment("Subview5")
        SyntheticRow(title: "Subview5", caption: "Computed @ViewBuilder property", systemImage: "5.circle")
    }

    @ViewBuilder
    private var subview6: some View {
        let _ = BodyCounter.shared.increment("Subview6")
        SyntheticRow(title: "Subview6", caption: "Computed @ViewBuilder property", systemImage: "6.circle")
    }

    // MARK: - @ViewBuilder funcs taking parameters

    @ViewBuilder
    private func subview7(_ label: String) -> some View {
        let _ = BodyCounter.shared.increment("Subview7")
        SyntheticRow(title: "Subview7", caption: "@ViewBuilder func(label) — \(label)", systemImage: "7.circle")
    }

    @ViewBuilder
    private func subview8(_ label: String, index: Int) -> some View {
        let _ = BodyCounter.shared.increment("Subview8")
        SyntheticRow(title: "Subview8", caption: "@ViewBuilder func(label, index: \(index)) — \(label)", systemImage: "8.circle")
    }
}

/// Identical row used by both style implementations so the rendered tree
/// is structurally identical between A and B. The body counter fires from
/// the *call site* (Subview1…Subview8), not here, so this row's own body
/// cost is the same in both implementations.
struct SyntheticRow: View {
    let title: String
    let caption: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title2)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(caption).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(.thinMaterial, in: .rect(cornerRadius: 10))
    }
}
