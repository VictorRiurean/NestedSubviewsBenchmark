//
//  AccountModel.swift
//  NestedSubviewsBenchmark
//
//  @Observable model for the account-dashboard surface. Carries every
//  source of state the dashboard sections might depend on so we can drive
//  controlled change patterns from XCUITests:
//
//    - parentTick: changes only on the dashboard root, no section reads it
//    - balance: only the balance header observes it
//    - cards / transactions / quickActions: only their owning sections read them
//    - liveTicker: continuously mutated value driving a 60-fps banner
//    - showPromo: drives the promo banner section
//
//  This separation lets each scenario isolate the cost of "@ViewBuilder
//  re-runs even when the data it shows did not change."
//

import Foundation
import Observation

@Observable
@MainActor
final class AccountModel {
    var parentTick: Int = 0
    var balance: Decimal = 4823.17
    var liveTicker: Double = 0
    var showPromo: Bool = true

    var cards: [BankCard] = BankCard.sample
    var quickActions: [QuickAction] = QuickAction.sample
    var transactions: [Transaction] = Transaction.sample(count: 200)

    private var tickerTask: Task<Void, Never>?

    func tickParent() {
        parentTick &+= 1
    }

    func refreshBalance() {
        balance += Decimal(Double.random(in: -120...250))
    }

    func startLiveTicker() {
        guard tickerTask == nil else { return }
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                await MainActor.run {
                    self?.liveTicker = (self?.liveTicker ?? 0) + 0.0125
                }
            }
        }
    }

    func stopLiveTicker() {
        tickerTask?.cancel()
        tickerTask = nil
    }
}

struct BankCard: Identifiable, Hashable {
    let id: UUID
    var label: String
    var last4: String
    var color: String

    static let sample: [BankCard] = [
        BankCard(id: UUID(), label: "Everyday", last4: "4421", color: "blue"),
        BankCard(id: UUID(), label: "Travel",   last4: "9032", color: "purple"),
        BankCard(id: UUID(), label: "Savings",  last4: "1185", color: "green"),
        BankCard(id: UUID(), label: "Business", last4: "7740", color: "orange")
    ]
}

struct QuickAction: Identifiable, Hashable {
    let id: UUID
    var title: String
    var systemImage: String

    static let sample: [QuickAction] = [
        QuickAction(id: UUID(), title: "Transfer", systemImage: "arrow.left.arrow.right"),
        QuickAction(id: UUID(), title: "Pay",      systemImage: "creditcard"),
        QuickAction(id: UUID(), title: "Top up",   systemImage: "plus.circle"),
        QuickAction(id: UUID(), title: "Invest",   systemImage: "chart.line.uptrend.xyaxis"),
        QuickAction(id: UUID(), title: "Cards",    systemImage: "rectangle.stack")
    ]
}

struct Transaction: Identifiable, Hashable {
    let id: UUID
    var merchant: String
    var category: String
    var amount: Decimal
    var date: Date

    static func sample(count: Int) -> [Transaction] {
        let merchants = [
            "Starbucks", "Amazon", "Uber", "Apple", "Lidl", "Spotify",
            "Netflix", "Steam", "Booking", "Lufthansa", "IKEA", "Tesco"
        ]
        let categories = ["Coffee", "Shopping", "Travel", "Subscription", "Groceries", "Other"]
        let now = Date()
        var result: [Transaction] = []
        result.reserveCapacity(count)
        for i in 0..<count {
            let raw = Double((i % 17) + 1) * -3.71 + Double(i % 5)
            let amount = Decimal(raw)
            let merchant = merchants[i % merchants.count]
            let category = categories[i % categories.count]
            let offset = TimeInterval(-i * 3600)
            result.append(Transaction(
                id: UUID(),
                merchant: merchant,
                category: category,
                amount: amount,
                date: now.addingTimeInterval(offset)
            ))
        }
        return result
    }
}
