//
//  NestedStructDashboard.swift
//  NestedSubviewsBenchmark
//
//  Mirror of ViewBuilderDashboard implemented as private structs. The
//  rendered output is identical at the view-tree level. Each section
//  takes only the slice of the model it actually needs, so SwiftUI can
//  compare inputs and skip body re-evaluation when nothing relevant
//  changed.
//

import SwiftUI

struct NestedStructDashboard: View {
    @Bindable var model: AccountModel

    var body: some View {
        let _ = BodyCounter.shared.increment("Dashboard")

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BalanceHeader(balance: model.balance, parentTick: model.parentTick)
                CardsCarousel(cards: model.cards)
                QuickActionsStrip(actions: model.quickActions)
                LiveTickerBanner(value: model.liveTicker)
                PromoBanner(visible: model.showPromo)
                TransactionsList(transactions: model.transactions)
            }
            .padding(.horizontal)
            .padding(.top, 8)
        }
    }
}

// MARK: - Section structs

private struct BalanceHeader: View {
    let balance: Decimal
    let parentTick: Int

    var body: some View {
        let _ = BodyCounter.shared.increment("BalanceHeader")
        VStack(alignment: .leading, spacing: 4) {
            Text("Available balance").font(.caption).foregroundStyle(.secondary)
            Text(balance.formatted(.currency(code: "EUR")))
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .contentTransition(.numericText())
                .accessibilityIdentifier("BalanceValue")
            Text("Parent ticks: \(parentTick)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: .rect(cornerRadius: 14))
    }
}

private struct CardsCarousel: View {
    let cards: [BankCard]

    var body: some View {
        let _ = BodyCounter.shared.increment("CardsCarousel")
        VStack(alignment: .leading, spacing: 6) {
            Text("Cards").font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(cards) { card in
                        CardTile(card: card)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }
}

private struct QuickActionsStrip: View {
    let actions: [QuickAction]

    var body: some View {
        let _ = BodyCounter.shared.increment("QuickActions")
        VStack(alignment: .leading, spacing: 6) {
            Text("Quick actions").font(.headline)
            HStack(spacing: 14) {
                ForEach(actions) { action in
                    QuickActionButton(action: action)
                }
            }
        }
    }
}

private struct LiveTickerBanner: View {
    let value: Double

    var body: some View {
        let _ = BodyCounter.shared.increment("LiveTicker")
        HStack {
            Image(systemName: "bolt.horizontal.circle")
            Text("Live: \(String(format: "%.4f", value))")
                .font(.callout.monospacedDigit())
            Spacer()
        }
        .padding(10)
        .background(.thinMaterial, in: .rect(cornerRadius: 10))
    }
}

private struct PromoBanner: View {
    let visible: Bool

    var body: some View {
        let _ = BodyCounter.shared.increment("PromoBanner")
        if visible {
            HStack(spacing: 12) {
                Image(systemName: "sparkles").font(.title3)
                VStack(alignment: .leading) {
                    Text("Earn 4.2% on Savings").font(.headline)
                    Text("Move idle money in two taps.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding()
            .background(.tint.opacity(0.15), in: .rect(cornerRadius: 12))
        }
    }
}

private struct TransactionsList: View {
    let transactions: [Transaction]

    var body: some View {
        let _ = BodyCounter.shared.increment("TransactionsList")
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent transactions").font(.headline)
            LazyVStack(spacing: 6) {
                ForEach(transactions) { tx in
                    TransactionRow(transaction: tx)
                }
            }
        }
    }
}

private struct CardTile: View {
    let card: BankCard

    var body: some View {
        let _ = BodyCounter.shared.increment("CardTile")
        VStack(alignment: .leading, spacing: 8) {
            Text(card.label).font(.headline)
            Spacer(minLength: 24)
            Text("•••• \(card.last4)").font(.caption.monospaced()).foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 160, height: 92, alignment: .topLeading)
        .background(.regularMaterial, in: .rect(cornerRadius: 12))
    }
}

private struct QuickActionButton: View {
    let action: QuickAction

    var body: some View {
        let _ = BodyCounter.shared.increment("QuickAction")
        VStack(spacing: 4) {
            Image(systemName: action.systemImage)
                .font(.title3)
                .frame(width: 44, height: 44)
                .background(.thinMaterial, in: .circle)
            Text(action.title).font(.caption)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        let _ = BodyCounter.shared.increment("TransactionRow")
        NavigationLink(value: transaction) {
            HStack(spacing: 12) {
                Image(systemName: "creditcard.fill")
                    .font(.title3)
                    .frame(width: 36, height: 36)
                    .background(.thinMaterial, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(transaction.merchant).font(.callout)
                    Text(transaction.category).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Text(transaction.amount.formatted(.currency(code: "EUR")))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(transaction.amount < 0 ? Color.primary : Color.green)
            }
            .padding(10)
            .background(.thinMaterial, in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}
