# NestedSubviewsBenchmark

Empirical comparison between two ways of organising SwiftUI subviews:

1. **`@ViewBuilder` computed properties + `@ViewBuilder` funcs taking parameters.**
2. **Nested struct subviews** declared at file scope.

The repo exists to ground a single, opinionated migration recommendation captured in `PROPOSAL.md` and codified in `.cursor/skills/boy-scout-migrate-to-nested-substructs/SKILL.md`.

## What's in here

| Path | What it is |
|---|---|
| `NestedSubviewsBenchmark/` | The iOS app under test. Two surfaces (Synthetic A/B harness and a banking-app Account Dashboard), each implemented twice. |
| `NestedSubviewsBenchmarkUITests/` | XCUITests that drive scenarios + XCTest performance tests with `XCTClockMetric`/`XCTCPUMetric`/`XCTMemoryMetric`. |
| `tools/run_benchmarks.sh` | One-command runner: builds, runs body-count tests (and optionally perf tests), extracts results, renders charts. |
| `tools/extract_results.py` | Pulls XCTAttachment JSONs out of an `.xcresult` bundle into `Results/results.json`. |
| `tools/render_charts.py` | Renders bar charts and a markdown summary table from `results.json`. |
| `Results/` | Where every artifact lands: `results.json`, `charts/`, `metrics/`, optional `traces/`. |
| `PROPOSAL.md` | The proposal grounded in the numbers below. |
| `.cursor/skills/boy-scout-migrate-to-nested-substructs/` | The migration skill you can apply across SwiftUI codebases. |
| `.cursor/hooks/check-viewbuilder-smell.sh` | Hook that fires after the agent edits a `.swift` file and reminds it to apply the skill. |

## What we measure

Three independent layers:

1. **Per-view body-execution counts** *(primary signal)*. Every tracked subview increments an atomic counter from inside its `body`. The counter is invisible to SwiftUI's observation system so it never feeds back into rendering. This is the cleanest measurement of "how often did SwiftUI re-evaluate this body" and is the only one that runs cross-process correctly. The story in `PROPOSAL.md` is built on these.
2. **XCTest performance metrics** — `XCTClockMetric`, `XCTCPUMetric`, `XCTMemoryMetric` under `measure { }` driving the same scenarios. *Sanity check only:* these metrics observe the **UI test runner process**, not the **app under test**, so they cannot directly attribute body-evaluation cost — see `PROPOSAL.md` § XCTest performance metrics.
3. **Instruments traces** — recorded on a real device with the SwiftUI lane (see `Results/TRACE_RUNBOOK.md`). The lane reports body-update counts and severity per view inside the app process; we cross-check these against (1) on hardware.

## Scenarios

| ID | Where | What it does |
|---|---|---|
| `unrelated-tick` | Synthetic + Dashboard | Increments a parent-only `@State` counter. No tracked subview reads it. |
| `targeted-state` | Dashboard | Refreshes only `model.balance`. Only the balance section's inputs change. |
| `live-ticker` | Dashboard | Mutates a shared model field at ~60 Hz for a fixed window. Stresses diffing. |
| `scroll` | Dashboard | 20× swipe-up over the transactions list. |
| `navigate` | Dashboard | 8× push-then-pop a transaction-detail screen via `navigationDestination(for:)`. |

## Reproduce locally

```bash
# Default: booted simulator, body-count tests only.
./tools/run_benchmarks.sh

# Add XCTest performance tests (slower).
./tools/run_benchmarks.sh --with-perf

# Specific simulator or device by UDID.
./tools/run_benchmarks.sh --device 00008140-XXXXXXXX-XXXXXXXX
```

`Results/results.json`, `Results/charts/`, and `Results/metrics/` are populated when the run completes. For the Instruments lane (real device only), follow `Results/TRACE_RUNBOOK.md`.

## Requirements

- Xcode 26.4+ (the project targets iOS 26.4).
- Python 3.10+ for the tooling.
- For chart rendering: `pip install -r tools/requirements.txt`.

## Deliverable

The grounded recommendation is in `PROPOSAL.md`. The reusable migration recipe is in `.cursor/skills/boy-scout-migrate-to-nested-substructs/SKILL.md` and the agent-side hook that nudges the migration is in `.cursor/hooks/check-viewbuilder-smell.sh`.
