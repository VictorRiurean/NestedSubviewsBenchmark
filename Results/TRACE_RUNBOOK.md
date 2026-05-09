# Instruments Trace Runbook

This benchmark project pairs in-app body counters and XCTest performance metrics with **Instruments traces** captured via the SwiftUI lane. The body counters tell us *what* re-evaluated; Instruments tells us *what it cost in CPU and frame time*.

## Why a real device

The SwiftUI Instruments template **only populates the SwiftUI lane on a real device or the host Mac**. On the iOS Simulator the lane comes back empty. Use a connected modern iPhone (A16+) for these recordings.

## Prerequisites

- Cursor's `swiftui-expert-skill` installed at `~/.cursor/skills/swiftui-expert-skill/`. Its bundled scripts are what we drive below:
  - `scripts/record_trace.py`
  - `scripts/analyze_trace.py`
- Project built and installed on the device:
  ```bash
  xcodebuild -project NestedSubviewsBenchmark.xcodeproj \
             -scheme NestedSubviewsBenchmark \
             -configuration Debug \
             -destination 'platform=iOS,name=YOUR-PHONE-NAME' \
             build install
  ```
  (or run once from Xcode to install the dev build).

## Discover your device

```bash
SKILL_DIR="$HOME/.cursor/skills/swiftui-expert-skill"
python3 "$SKILL_DIR/scripts/record_trace.py" --list-devices | python3 -m json.tool
```

Pick an entry under `kind: devices` (a real, plugged-in iPhone). Note the `name` or `udid`.

## Recording protocol

We record one trace per (style, scenario) combination. Each trace is short (10–20 seconds) so they stay analysable.

### One-off recording (interactive)

```bash
SKILL_DIR="$HOME/.cursor/skills/swiftui-expert-skill"
python3 "$SKILL_DIR/scripts/record_trace.py" \
    --device "<your iPhone name or UDID>" \
    --attach "NestedSubviewsBenchmark" \
    --output Results/traces/dashboard-viewBuilder-unrelated-tick.trace
```

The script starts xctrace and prints `trace written: …` when you press `Ctrl+C`. While recording:

1. Open the app on the device.
2. Pick **Style: @ViewBuilder**, **Surface: Account Dashboard**, tap **Run benchmark**.
3. Tap **Tick parent** ~30 times (steady cadence).
4. Press `Ctrl+C` in the terminal.

Repeat with **Style: Nested Struct** for the comparison trace, output to `Results/traces/dashboard-nestedStruct-unrelated-tick.trace`.

### Recommended trace inventory

| Filename | Style | Surface | Scenario |
|---|---|---|---|
| `synthetic-viewBuilder-tick.trace` | @ViewBuilder | Synthetic | 50× tick |
| `synthetic-nestedStruct-tick.trace` | Nested Struct | Synthetic | 50× tick |
| `dashboard-viewBuilder-unrelated-tick.trace` | @ViewBuilder | Dashboard | 30× Tick parent |
| `dashboard-nestedStruct-unrelated-tick.trace` | Nested Struct | Dashboard | 30× Tick parent |
| `dashboard-viewBuilder-liveTicker.trace` | @ViewBuilder | Dashboard | Start ticker, wait 10 s, Stop |
| `dashboard-nestedStruct-liveTicker.trace` | Nested Struct | Dashboard | Start ticker, wait 10 s, Stop |
| `dashboard-viewBuilder-scroll.trace` | @ViewBuilder | Dashboard | 20× swipe up |
| `dashboard-nestedStruct-scroll.trace` | Nested Struct | Dashboard | 20× swipe up |
| `dashboard-viewBuilder-navigate.trace` | @ViewBuilder | Dashboard | 8× push/pop transaction detail |
| `dashboard-nestedStruct-navigate.trace` | Nested Struct | Dashboard | 8× push/pop transaction detail |

## Analysis

For each trace pair, run the analyzer:

```bash
SKILL_DIR="$HOME/.cursor/skills/swiftui-expert-skill"
python3 "$SKILL_DIR/scripts/analyze_trace.py" \
    --trace Results/traces/dashboard-viewBuilder-unrelated-tick.trace \
    --json-only --top 10 \
    > Results/traces/dashboard-viewBuilder-unrelated-tick.analysis.json

python3 "$SKILL_DIR/scripts/analyze_trace.py" \
    --trace Results/traces/dashboard-nestedStruct-unrelated-tick.trace \
    --json-only --top 10 \
    > Results/traces/dashboard-nestedStruct-unrelated-tick.analysis.json
```

The analyzer surfaces, per pair:

- **Top SwiftUI views** by body update count and severity score.
- **Cause graph** — which sources drove the updates (the parent's `@State`).
- **Main-thread coverage** during the captured window (≥75% = CPU-bound).
- **Hangs and animation hitches** if any.

For the @ViewBuilder traces you should see every section (`balanceHeader`, `cardsCarousel`, `liveTickerBanner`, `transactionsList`, …) high up in the body-update list. For the nested-struct traces only the views whose inputs actually changed should appear. That contrast is the headline finding for `PROPOSAL.md`.

## Capturing into the proposal

Drop key callouts from each `.analysis.json` into `PROPOSAL.md` Section 4 (Findings → Instruments). The skill's `references/trace-analysis.md` documents each field if you need to interpret an unfamiliar metric.
