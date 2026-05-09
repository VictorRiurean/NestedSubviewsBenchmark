#!/bin/bash
#
# run_benchmarks.sh
#
# Drives the full benchmark suite end-to-end:
#   1. Builds the app + tests for the supplied destination.
#   2. Runs all body-count UI tests (BodyCountUITests.*).
#   3. Optionally runs performance UI tests (PerformanceUITests.*) when
#      passed --with-perf (slower, do this on a real device).
#   4. Extracts attachments + perf metric CSVs into Results/.
#   5. Renders charts via tools/render_charts.py.
#
# Usage:
#   ./tools/run_benchmarks.sh                             # booted simulator, body-counts only
#   ./tools/run_benchmarks.sh --with-perf                 # add performance tests
#   ./tools/run_benchmarks.sh --device "<device-id>"      # specific device/simulator UDID
#

set -euo pipefail

PROJ_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJ_DIR"

DEVICE_ID=""
WITH_PERF=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --device) DEVICE_ID="$2"; shift 2 ;;
        --with-perf) WITH_PERF=1; shift ;;
        -h|--help)
            grep '^#' "$0" | head -25 | sed 's/^# \{0,1\}//'
            exit 0 ;;
        *) echo "unknown arg: $1"; exit 1 ;;
    esac
done

if [[ -z "$DEVICE_ID" ]]; then
    DEVICE_ID="$(xcrun simctl list devices booted -j 2>/dev/null \
        | python3 -c '
import json,sys
data = json.load(sys.stdin)
for runtime, devs in data["devices"].items():
    for d in devs:
        if d.get("state") == "Booted":
            print(d["udid"])
            sys.exit(0)
sys.exit(1)
' 2>/dev/null || true)"
fi

if [[ -z "$DEVICE_ID" ]]; then
    echo "error: no booted simulator found and --device not supplied"
    exit 1
fi

DEST="platform=iOS Simulator,id=$DEVICE_ID"

# A real device shows up under "id=<UDID>" without "Simulator".
if xcrun simctl list devices -j 2>/dev/null | grep -q "$DEVICE_ID"; then
    DEST="platform=iOS Simulator,id=$DEVICE_ID"
else
    DEST="platform=iOS,id=$DEVICE_ID"
fi

echo "destination: $DEST"

RESULT_DIR="$PROJ_DIR/Results"
mkdir -p "$RESULT_DIR"
XCRESULT="$RESULT_DIR/Run.xcresult"
rm -rf "$XCRESULT"

ONLY_TESTS=(-only-testing:NestedSubviewsBenchmarkUITests/BodyCountUITests)
if [[ "$WITH_PERF" -eq 1 ]]; then
    ONLY_TESTS+=(-only-testing:NestedSubviewsBenchmarkUITests/PerformanceUITests)
fi

# caffeinate -i prevents idle sleep for the duration of the build/test;
# losing the simulator state mid-run wastes 10+ minutes.
caffeinate -i xcodebuild test \
    -project NestedSubviewsBenchmark.xcodeproj \
    -scheme NestedSubviewsBenchmark \
    -destination "$DEST" \
    -resultBundlePath "$XCRESULT" \
    "${ONLY_TESTS[@]}" \
    | tail -120

python3 tools/extract_results.py "$XCRESULT" --out "$RESULT_DIR"

if [[ -f "$RESULT_DIR/results.json" ]]; then
    if command -v python3 >/dev/null 2>&1; then
        python3 tools/render_charts.py --results "$RESULT_DIR/results.json" --out "$RESULT_DIR/charts" || true
    fi
fi

echo "done. Results in $RESULT_DIR"
