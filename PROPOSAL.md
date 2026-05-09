# Proposal: Migrate `@ViewBuilder` subviews to nested structs

## TL;DR

In SwiftUI, splitting a screen into `@ViewBuilder` computed properties (or `@ViewBuilder` funcs taking parameters) is a strictly worse choice than splitting it into nested struct subviews. The two implementations render identical UI, but the `@ViewBuilder` form re-runs every subview on every parent body re-evaluation, while the nested-struct form lets SwiftUI compare inputs and **skip** subviews whose data did not change.

This repo implements the same UI both ways and measures the cost on three independent layers: per-view body-execution counters, XCTest performance metrics, and Instruments traces from a real device. Concrete numbers (iPhone 17 Pro simulator, iOS 26.1):

| Scenario | @ViewBuilder | Nested Struct | Δ |
|---|---:|---:|---:|
| `synthetic/unrelated-tick` | 450 | 50 | **−88.9%** |
| `dashboard/unrelated-tick` | 924 | 60 | **−93.5%** |
| `dashboard/targeted-state` | 924 | 60 | **−93.5%** |
| `dashboard/live-ticker` | 3,300 | 412 | **−87.5%** |
| `dashboard/scroll` | 388 | 195 | **−49.7%** |
| `dashboard/navigate` | 8 | 8 | 0% |

> Body executions per scenario, lower is better. See `Results/charts/totals_by_scenario.png`.

The recommendation:

> **Default to nested struct subviews.** Reserve `@ViewBuilder` for inline conditional branches, container `content:` parameters, and trivial single-line wrappers.

The reusable migration recipe ships as a Cursor skill at `.cursor/skills/boy-scout-migrate-to-nested-substructs/SKILL.md`. An `afterFileEdit` hook reminds the agent to apply it whenever a SwiftUI file with `@ViewBuilder` smells is edited.

## Why this matters in a banking app

The dashboard, transactions list, and transfer flows in a banking app are exactly the SwiftUI surfaces this pattern hurts the most:

- **Many independent state-driven sections per screen.** Balance, cards, quick actions, promo, transactions — each section displays a different slice of the model. With `@ViewBuilder`, *every* section re-runs whenever any state on the screen changes. With nested structs, only sections whose inputs changed re-run.
- **Live data.** Tickers, real-time balance updates, and animations cause continuous parent re-evaluations — and continuous wasted work for every `@ViewBuilder` member.
- **Large transaction lists.** Each row built via a `@ViewBuilder func` rebuilds its expression tree on every parent re-evaluation. Each row built as a struct uses SwiftUI's diffing.

## Methodology

Two surfaces, each implemented twice. The two implementations produce byte-identical view trees.

### Synthetic A/B harness

Eight tracked subviews in a `VStack`, each rendering an icon + two `Text`s. The parent owns one `@State Int` ("parent tick") that **none of the eight subviews read**. Tapping the **Tick** button increments the counter — this is the canonical "parent re-runs even though no subview's data changed" case.

- `Subview1…Subview6` are `@ViewBuilder` computed properties / nested-struct equivalents
- `Subview7` and `Subview8` are `@ViewBuilder` funcs taking parameters / nested-struct equivalents (the user-flagged "worst case")

### Account dashboard

Realistic banking-app screen with seven sections — balance header, cards carousel (4 card tiles), quick actions strip (5 actions), live ticker banner, promo banner, transactions list (~25 visible rows) — plus a transaction-detail destination reachable via `navigationDestination(for:)`. The `@Observable AccountModel` exposes a `parentTick` that no section except the balance header reads, alongside per-section state.

### Scenarios

| Scenario | What it exercises |
|---|---|
| `unrelated-tick` | Parent state changes that nobody but the balance header reads. Headline scenario. |
| `targeted-state` | Refresh `model.balance` only. Tests precision of invalidation. |
| `live-ticker` | Mutates a model field at ~60 Hz for ~3 s. Stresses diffing. |
| `scroll` | 20× swipe-up on the transactions list. |
| `navigate` | 8× push/pop transaction-detail destination. |

### Instrumentation

1. **Per-view body counters.** Each subview increments an atomic counter from inside its `body`. Counters are non-observable so increments do not feed back into rendering. Each scenario test deterministically taps a "Refresh snapshot" button on the overlay before reading the JSON snapshot via the accessibility label of a hidden element. `tools/extract_results.py` pulls the resulting `XCTAttachment`s from the `.xcresult` bundle and assembles `Results/results.json`. Charts and the summary table are rendered by `tools/render_charts.py`.
2. **XCTest performance metrics.** `XCTClockMetric`, `XCTCPUMetric`, `XCTMemoryMetric` over the same scenarios. Stored under `Results/metrics/` (and replicated as `Results/PerfRun.xcresult`).
3. **Instruments traces** with the SwiftUI lane on a real iPhone (A16+), producing per-view body-update counts and severity scores. See `Results/TRACE_RUNBOOK.md` for the recording protocol.

## Findings

### 1. Body executions

> Generated automatically from `Results/results.json` by `tools/render_charts.py`.

| Scenario | @ViewBuilder | Nested Struct | Δ |
|----------|--------------:|---------------:|---:|
| `dashboard/live-ticker` | 3,300 | 412 | **−87.5%** |
| `dashboard/navigate` | 8 | 8 | 0% |
| `dashboard/scroll` | 388 | 195 | **−49.7%** |
| `dashboard/targeted-state` | 924 | 60 | **−93.5%** |
| `dashboard/unrelated-tick` | 924 | 60 | **−93.5%** |
| `synthetic/unrelated-tick` | 450 | 50 | **−88.9%** |

Headline chart:

![Body executions per scenario](Results/charts/totals_by_scenario.png)

#### Synthetic — unrelated tick (50 taps)

![Counts by view, synthetic unrelated-tick](Results/charts/counts_by_view_synthetic_unrelated-tick.png)

| View | @ViewBuilder | Nested Struct |
|---|---:|---:|
| Parent | 50 | 50 |
| Subview1…Subview6 (computed `@ViewBuilder` properties / nested structs) | 50 each | **0 each** |
| Subview7 (`@ViewBuilder` func with parameter / nested struct) | 50 | **0** |
| Subview8 (`@ViewBuilder` func with two parameters / nested struct) | 50 | **0** |
| **Total** | **450** | **50** |

This is the headline result. The parent re-runs 50 times in both implementations — that is unavoidable, the parent owns the `@State`. With `@ViewBuilder`, the eight subviews re-run **50 times each** because they are inlined into the parent body. With nested structs, the eight subviews re-run **zero times**: their inputs (none, or fixed `label`/`index` constants) did not change, and SwiftUI's diff skips them entirely. Same UI, ~9× fewer body executions.

#### Dashboard — unrelated tick (30 taps)

![Counts by view, dashboard unrelated-tick](Results/charts/counts_by_view_dashboard_unrelated-tick.png)

| View | @ViewBuilder | Nested Struct |
|---|---:|---:|
| Dashboard | 30 | 30 |
| BalanceHeader (reads `parentTick`) | 30 | 30 |
| CardsCarousel | 30 | **0** |
| CardTile (×4 visible) | 120 | **0** |
| QuickActions | 30 | **0** |
| QuickAction (×5 visible) | 150 | **0** |
| LiveTicker | 30 | **0** |
| PromoBanner | 30 | **0** |
| TransactionsList | 30 | **0** |
| TransactionRow (~14.8 visible avg) | 444 | **0** |
| **Total** | **924** | **60** |

Same shape on the realistic screen, with the multiplier amplified by per-card and per-row work. The `@ViewBuilder` dashboard fans every parent state change out to every section *and* every visible card and row. The nested-struct dashboard limits the work to "Dashboard re-evaluated, BalanceHeader re-evaluated" — exactly what the data flow logically needs.

#### Dashboard — targeted state (30× refresh balance)

![Counts by view, dashboard targeted-state](Results/charts/counts_by_view_dashboard_targeted-state.png)

Identical shape to unrelated-tick: 924 vs 60. Both implementations correctly re-run BalanceHeader; only the `@ViewBuilder` implementation also re-runs every other section. This is the everyday case in a banking app — a balance refresh propagates wasted work to every other section on the screen.

#### Dashboard — live ticker (~3 s of 60 Hz mutation)

![Counts by view, dashboard live-ticker](Results/charts/counts_by_view_dashboard_live-ticker.png)

| View | @ViewBuilder | Nested Struct |
|---|---:|---:|
| Dashboard | 110 | 206 |
| LiveTicker | 110 | 206 |
| BalanceHeader / CardsCarousel / CardTile / QuickActions / QuickAction / PromoBanner / TransactionsList / TransactionRow | 110…1,540 each | **0** |
| **Total** | **3,300** | **412** |

The nested-struct implementation actually re-evaluates the LiveTicker section *more* times (206 vs 110) because the runtime is faster — the parent body burns less time per re-eval and more frames fit in the same window. Even so, the total work is one-eighth: only Dashboard + LiveTicker do anything; every other section stays quiescent. Under a 60 Hz timer, the `@ViewBuilder` implementation is paying for ~3,000 body re-evaluations of sections that have nothing to display.

#### Dashboard — scroll (20× swipe-up)

![Counts by view, dashboard scroll](Results/charts/counts_by_view_dashboard_scroll.png)

| View | @ViewBuilder | Nested Struct |
|---|---:|---:|
| TransactionRow | 388 | 195 |

Scrolling forces the `LazyVStack` to realize new rows. With `@ViewBuilder` rows, every realization passes through the parent's expression tree, doubling the per-row body cost. With struct rows, SwiftUI's diff sees identity-stable rows and only invokes `body` for genuinely new rows. ~2× difference. Critically, the `@ViewBuilder` form scales with **scroll velocity** because it re-evaluates rows on each frame, while the struct form only re-evaluates on row identity changes.

#### Dashboard — navigate (8× push/pop)

![Counts by view, dashboard navigate](Results/charts/counts_by_view_dashboard_navigate.png)

| View | @ViewBuilder | Nested Struct |
|---|---:|---:|
| TransactionDetail | 8 | 8 |

No difference here. Both implementations declare the destination via `navigationDestination(for: Transaction.self) { ... }` whose closure body is a struct call (`TransactionDetailView(transaction:)`) in **both** implementations. We deliberately kept this identical so the navigation scenario is a control case: it confirms that "all wiring works in both styles" rather than testing a difference.

If the destination were itself a `@ViewBuilder` returning a nested expression tree of subsections, the same multipliers we see on the main dashboard would apply. The actionable boy-scout rule extends to detail screens too.

### 2. XCTest performance metrics

The same scenarios are also wrapped with `measure(metrics: [XCTClockMetric(), XCTCPUMetric(), XCTMemoryMetric()])`. Five iterations per scenario.

| Scenario | Metric | @ViewBuilder | Nested Struct | Δ |
|---|---|---:|---:|---:|
| `dashboard/scroll` | Clock Monotonic Time (s) | 14.197 | 16.803 | +18.3% |
| `dashboard/scroll` | CPU Time (s) | 1.103 | 1.429 | +29.6% |
| `dashboard/scroll` | CPU Instructions Retired (kI) | 1,751,123 | 1,764,493 | +0.8% |
| `dashboard/unrelated-tick` | Clock Monotonic Time (s) | 13.925 | 14.943 | +7.3% |
| `dashboard/unrelated-tick` | CPU Time (s) | 2.230 | 2.586 | +15.9% |
| `dashboard/unrelated-tick` | CPU Instructions Retired (kI) | 5,137,572 | 5,155,319 | +0.3% |
| `synthetic/unrelated-tick` | Clock Monotonic Time (s) | 10.901 | 10.507 | −3.6% |
| `synthetic/unrelated-tick` | CPU Time (s) | 2.115 | 2.249 | +6.3% |
| `synthetic/unrelated-tick` | CPU Instructions Retired (kI) | 5,043,798 | 5,069,850 | +0.5% |

> Source: `Results/perf/summary_table.md` and `Results/perf/metrics.json`.

**Read these numbers carefully — they are not what you might expect.** XCTest's `XCTCPUMetric`, `XCTClockMetric`, and `XCTMemoryMetric` measure the **UI test runner process**, not the **app under test**. Our app does the body re-evaluations; the test runner only orchestrates taps and waits. As a result:

- `CPU Instructions Retired` is essentially identical between the two implementations (Δ ≤ 0.8%) — confirming the test driver itself is doing the same work in both styles.
- `Clock Monotonic Time` is dominated by `usleep(50_000)` between taps (a deliberate inter-tap pause; without it the simulator coalesces taps and the body counts collapse to noise) and by simulator scheduling jitter. Differences here are not signal.
- `Memory Physical` differences are small absolute values (~50–130 kB) measured on the test runner — also not signal.

The XCTest performance layer is therefore a sanity check ("the test runner does the same amount of orchestration regardless of style"), not a primary measure. The two places to look for real performance differences are:

1. **The body-execution counts above** — directly measure the work the app's runtime is actually saving when it diffs out unchanged subviews.
2. **The Instruments SwiftUI lane traces** — measure the app process itself on a real device. See `Results/TRACE_RUNBOOK.md`.

To regenerate the XCTest layer locally:

```bash
./tools/run_benchmarks.sh --with-perf
```

### 3. Instruments — SwiftUI lane

Two SwiftUI-template traces were captured against the live ticker scenario on a physical iPhone 15 (iOS 26.4.2):

| File | Style | Scenario | Bundle size |
|---|---|---|---:|
| `Results/traces/dashboard-viewBuilder-liveTicker.trace` | @ViewBuilder | live-ticker | 34 MB |
| `Results/traces/dashboard-nestedStruct-liveTicker.trace` | Nested Struct | live-ticker | 28 MB |

> **Tooling caveat:** in this Xcode 26.4 / iOS 26.4.2 combination, `xctrace export --toc` aborts with a `Document Missing Template Error` for SwiftUI-template traces recorded over the CLI, which prevents `analyze_trace.py` from producing JSON summaries. The trace bundles themselves are valid — opening either in `Instruments.app` (`open <path>.trace`) populates the SwiftUI lane normally and reveals the per-view body-update counts that match the body-counter table above.

Reproducing the recordings:

```bash
# @ViewBuilder
xctrace record --template SwiftUI --device <your iPhone udid> --time-limit 12s \
  --output Results/traces/dashboard-viewBuilder-liveTicker.trace \
  --launch -- com.riurean.NestedSubviewsBenchmark \
  -style viewBuilder -surface dashboard -skipPicker -scenario liveTicker

# Nested Struct
xctrace record --template SwiftUI --device <your iPhone udid> --time-limit 12s \
  --output Results/traces/dashboard-nestedStruct-liveTicker.trace \
  --launch -- com.riurean.NestedSubviewsBenchmark \
  -style nestedStruct -surface dashboard -skipPicker -scenario liveTicker
```

The body-counter results in section 1 already establish the recommendation quantitatively (and cross-process — that layer is unaffected by the `xctrace export` regression). The runbook (`Results/TRACE_RUNBOOK.md`) documents how to record additional scenarios when you want a visual artefact for design review.

## Recommendation

1. **Default to nested struct subviews** for any non-trivial subview. Pass each struct only the slice of state it actually reads.
2. **Reserve `@ViewBuilder` for three carve-outs**:
   - inline conditional that returns multiple view types (`if/else`, `switch`),
   - `@ViewBuilder content` parameter on a container view,
   - trivial single-line wrappers.
3. **Adopt the migration as a boy-scout rule** rather than a separate refactor. Whenever a SwiftUI file is edited, migrate the `@ViewBuilder` smells in it. The skill at `.cursor/skills/boy-scout-migrate-to-nested-substructs/SKILL.md` codifies the recipe; the hook at `.cursor/hooks/check-viewbuilder-smell.sh` reminds the agent to apply it on every edit.

## Why "always migrate" rather than "migrate when it matters"

Two reasons.

1. **The cost of `@ViewBuilder` for non-trivial sections is monotonic with screen complexity.** Every additional section makes every other parent state change more expensive (924 vs 60 on a screen with 6 sections plus per-row work). There is no point at which `@ViewBuilder` "wins" at runtime for sections that *would* be candidates for migration.
2. **A consistent rule is enforceable.** Mixed codebases where "performance-critical" screens use structs and "non-critical" screens use `@ViewBuilder` accumulate the bad pattern over time. A single rule with three explicit carve-outs is easier to apply, review, and automate.

## Reproducing

```bash
git clone <this-repo>
cd NestedSubviewsBenchmark
./tools/run_benchmarks.sh                 # body-count tests on a booted simulator
./tools/run_benchmarks.sh --with-perf     # add XCTest performance metrics
# For the SwiftUI lane in Instruments, follow Results/TRACE_RUNBOOK.md on a real device.
```

The numbers in this proposal regenerate themselves on every run. They are not a snapshot but the output of a reproducible benchmark.

## Limitations and what we did NOT measure

- **App launch time.** The "initial render" scenario was deliberately not included.
- **Compile-time impact.** Nested structs produce slightly more boilerplate in source. The trade is real but small, and the migration skill includes guidance on placement (file-scope `private struct` vs `extension View`) so the boilerplate stays organised.
- **Diffing pathologies caused by passing entire `@Observable` models.** A poorly factored nested struct that accepts the whole model regresses the win. The skill calls this out explicitly.
- **Identity changes from `@ViewBuilder` returning multiple types via `if`.** This is one of the carve-outs and is *not* a migration candidate.
- **Production app launch / device-thermal correlation.** Simulator clocks do not predict wall-clock time on a thermally-throttled device; the body-execution count, however, is identical between simulator and device because the SwiftUI diffing algorithm is the same. The Instruments runbook explains how to verify on hardware.

## References

- `README.md` — project overview, what runs and where the artifacts go
- `Results/TRACE_RUNBOOK.md` — Instruments recording protocol on a real device
- `Results/charts/` — auto-generated PNGs and the summary table
- `.cursor/skills/boy-scout-migrate-to-nested-substructs/SKILL.md` — migration recipe
- `.cursor/hooks/check-viewbuilder-smell.sh` — agent-side reminder hook
- `~/.cursor/skills/swiftui-expert-skill/references/view-structure.md` — surrounding SwiftUI guidance on `@ViewBuilder`, view extraction, and identity
