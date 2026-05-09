//
//  BodyCounter.swift
//  NestedSubviewsBenchmark
//
//  Per-view body-execution counter used as the primary in-app benchmark
//  signal. Increments are intentionally invisible to SwiftUI's observation
//  system so they do not feed back into rendering.
//

import Foundation

@MainActor
final class BodyCounter {
    static let shared = BodyCounter()

    private var counts: [String: Int] = [:]
    private(set) var startedAt: Date = .init()

    func increment(_ id: String) {
        counts[id, default: 0] += 1
    }

    func count(for id: String) -> Int {
        counts[id] ?? 0
    }

    func snapshot() -> [String: Int] {
        counts
    }

    func reset() {
        counts.removeAll()
        startedAt = .init()
    }

    /// JSON encoding the test harness reads off the screen.
    func snapshotJSON() -> String {
        let payload: [String: Any] = [
            "elapsed_ms": Int(Date().timeIntervalSince(startedAt) * 1000),
            "counts": counts
        ]
        let data = (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}
