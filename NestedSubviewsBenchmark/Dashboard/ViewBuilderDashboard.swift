//
//  ViewBuilderDashboard.swift
//  NestedSubviewsBenchmark
//
//  Implementation of the account dashboard using @ViewBuilder computed
//  properties (sections that take no parameters) and @ViewBuilder funcs
//  with parameters (sections that consume a slice of the model).
//
//  The model is referenced via @Bindable so SwiftUI can correctly diff
//  property reads from the @Observable. When the parent body re-runs,
//  every @ViewBuilder member runs along with it — that is the cost we
//  are measuring.
//

import SwiftUI

struct ViewBuilderDashboard: View {
    @Bindable var model: AccountModel

    var body: some View {
        let _ = BodyCounter.shared.increment("Dashboard")

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                balanceHeader
                cardsCarousel
                quickActionsStrip
                liveTickerBanner
                promoBanner(model.showPromo)
                transactionsList(model.transactions)
            }
            .padding(.horizontal)
            .padding(.top, 8)
        }
    }

    // MARK: - @ViewBuilder computed properties (no parameters)

    @ViewBuilder
    private var balanceHeader: some View {
        let _ = BodyCounter.shared.increment("BalanceHeader")
        VStack(alignment: .leading, spacing: 4) {
            Text("Available balance").font(.caption).foregroundStyle(.secondary)
            Text(model.balance.formatted(.currency(code: "EUR")))
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .contentTransition(.numericText())
                .accessibilityIdentifier("BalanceValue")
            Text("Parent ticks: \(model.parentTick)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: .rect(cornerRadius: 14))
    }

    @ViewBuilder
    private var cardsCarousel: some View {
        let _ = BodyCounter.shared.increment("CardsCarousel")
        VStack(alignment: .leading, spacing: 6) {
            Text("Cards").font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(model.cards) { card in
                        cardTile(card)
                    }
                }
                .padding(.horizontal, 2)
            }
        }
    }

    @ViewBuilder
    private var quickActionsStrip: some View {
        let _ = BodyCounter.shared.increment("QuickActions")
        VStack(alignment: .leading, spacing: 6) {
            Text("Quick actions").font(.headline)
            HStack(spacing: 14) {
                ForEach(model.quickActions) { action in
                    quickAction(action)
                }
            }
        }
    }

    @ViewBuilder
    private var liveTickerBanner: some View {
        let _ = BodyCounter.shared.increment("LiveTicker")
        HStack {
            Image(systemName: "bolt.horizontal.circle")
            Text("Live: \(String(format: "%.4f", model.liveTicker))")
                .font(.callout.monospacedDigit())
            Spacer()
        }
        .padding(10)
        .background(.thinMaterial, in: .rect(cornerRadius: 10))
    }

    // MARK: - @ViewBuilder funcs taking parameters (the user's worst case)

    @ViewBuilder
    private func promoBanner(_ visible: Bool) -> some View {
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
        } else {
            EmptyView()
        }
    }

    @ViewBuilder
    private func transactionsList(_ transactions: [Transaction]) -> some View {
        let _ = BodyCounter.shared.increment("TransactionsList")
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent transactions").font(.headline)
            LazyVStack(spacing: 6) {
                ForEach(transactions) { tx in
                    transactionRow(tx)
                }
            }
        }
    }

    @ViewBuilder
    private func cardTile(_ card: BankCard) -> some View {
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

    @ViewBuilder
    private func quickAction(_ action: QuickAction) -> some View {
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

    @ViewBuilder
    private func transactionRow(_ tx: Transaction) -> some View {
        let _ = BodyCounter.shared.increment("TransactionRow")
        NavigationLink(value: tx) {
            HStack(spacing: 12) {
                Image(systemName: "creditcard.fill")
                    .font(.title3)
                    .frame(width: 36, height: 36)
                    .background(.thinMaterial, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tx.merchant).font(.callout)
                    Text(tx.category).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Text(tx.amount.formatted(.currency(code: "EUR")))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(tx.amount < 0 ? Color.primary : Color.green)
            }
            .padding(10)
            .background(.thinMaterial, in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}
