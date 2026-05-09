//
//  TransactionDetailView.swift
//  NestedSubviewsBenchmark
//
//  Shared destination view used by the dashboard's NavigationStack.
//  Counted so we can attribute navigation-destination construction cost
//  to each implementation style.
//

import SwiftUI

struct TransactionDetailView: View {
    let transaction: Transaction
    let style: SubviewStyle

    var body: some View {
        let _ = BodyCounter.shared.increment("TransactionDetail")
        Form {
            Section("Merchant") {
                LabeledContent("Name", value: transaction.merchant)
                LabeledContent("Category", value: transaction.category)
            }
            Section("Amount") {
                LabeledContent("Amount", value: transaction.amount.formatted(.currency(code: "EUR")))
                LabeledContent("Date", value: transaction.date.formatted(date: .abbreviated, time: .shortened))
            }
            Section {
                Text("Style under test: \(style.displayName)")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(transaction.merchant)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("TransactionDetailRoot")
    }
}
