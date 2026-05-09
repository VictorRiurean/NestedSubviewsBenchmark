//
//  SyntheticNestedStruct.swift
//  NestedSubviewsBenchmark
//
//  Nested-struct implementation of the synthetic surface. The eight
//  subviews are private structs declared in the same file. The rendered
//  output is byte-for-byte identical to SyntheticViewBuilder.
//
//  When `parentTick` changes, SwiftUI re-runs the parent body, but each
//  subview struct has *no* stored properties that depend on parentTick,
//  so SwiftUI's diff sees the inputs unchanged and skips calling each
//  subview's body.
//

import SwiftUI

struct SyntheticNestedStruct: View {
    let parentTick: Int
    private let label: String = "Synthetic"

    var body: some View {
        let _ = BodyCounter.shared.increment("Parent")

        VStack(spacing: 12) {
            Text("Parent ticks: \(parentTick)")
                .font(.callout.bold())

            ScrollView {
                VStack(spacing: 8) {
                    Subview1()
                    Subview2()
                    Subview3()
                    Subview4()
                    Subview5()
                    Subview6()
                    Subview7(label: label)
                    Subview8(label: label, index: 8)
                }
                .padding(.horizontal)
            }
        }
    }
}

// MARK: - Nested struct subviews
//
// Declared at file scope to keep performance characteristics identical to
// the more common `private struct` pattern. Putting them inside an
// `extension View` namespace block (as the user's example shows) is purely
// organisational and has no runtime effect.

private struct Subview1: View {
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview1")
        SyntheticRow(title: "Subview1", caption: "Nested struct", systemImage: "1.circle")
    }
}

private struct Subview2: View {
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview2")
        SyntheticRow(title: "Subview2", caption: "Nested struct", systemImage: "2.circle")
    }
}

private struct Subview3: View {
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview3")
        SyntheticRow(title: "Subview3", caption: "Nested struct", systemImage: "3.circle")
    }
}

private struct Subview4: View {
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview4")
        SyntheticRow(title: "Subview4", caption: "Nested struct", systemImage: "4.circle")
    }
}

private struct Subview5: View {
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview5")
        SyntheticRow(title: "Subview5", caption: "Nested struct", systemImage: "5.circle")
    }
}

private struct Subview6: View {
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview6")
        SyntheticRow(title: "Subview6", caption: "Nested struct", systemImage: "6.circle")
    }
}

private struct Subview7: View {
    let label: String
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview7")
        SyntheticRow(title: "Subview7", caption: "Nested struct(label) — \(label)", systemImage: "7.circle")
    }
}

private struct Subview8: View {
    let label: String
    let index: Int
    var body: some View {
        let _ = BodyCounter.shared.increment("Subview8")
        SyntheticRow(title: "Subview8", caption: "Nested struct(label, index: \(index)) — \(label)", systemImage: "8.circle")
    }
}
