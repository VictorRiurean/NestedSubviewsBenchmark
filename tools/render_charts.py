#!/usr/bin/env python3
"""
Render PNG charts from results.json produced by tools/extract_results.py.

Usage:
    python3 tools/render_charts.py --results Results/results.json --out Results/charts

Charts produced:
    totals_by_scenario.png   -- grouped bar chart, one bar per (scenario, style),
                                showing total body executions across all subviews
    counts_by_view_<scenario>.png -- per-view comparison for each scenario
    summary_table.md         -- markdown table the proposal embeds
"""
from __future__ import annotations

import argparse
import json
from collections import defaultdict
from pathlib import Path

try:
    import matplotlib.pyplot as plt
except ImportError as exc:  # pragma: no cover
    raise SystemExit(
        "matplotlib is required. Install with: pip install -r tools/requirements.txt"
    ) from exc


STYLE_ORDER = ["viewBuilder", "nestedStruct"]
STYLE_LABELS = {"viewBuilder": "@ViewBuilder", "nestedStruct": "Nested Struct"}


def load_results(path: Path) -> list[dict]:
    return json.loads(path.read_text())


def chart_totals(results: list[dict], out: Path) -> Path:
    by_scenario_style: dict[tuple[str, str], int] = defaultdict(int)
    scenarios: list[str] = []
    for r in results:
        key = (f"{r['surface']}/{r['scenario']}", r["style"])
        by_scenario_style[key] = r["total_body_runs"]
        if key[0] not in scenarios:
            scenarios.append(key[0])

    fig, ax = plt.subplots(figsize=(max(7, len(scenarios) * 1.3), 4.5))
    width = 0.38
    xs = list(range(len(scenarios)))

    for i, style in enumerate(STYLE_ORDER):
        ys = [by_scenario_style.get((s, style), 0) for s in scenarios]
        offset = (i - 0.5) * width
        bars = ax.bar([x + offset for x in xs], ys, width=width, label=STYLE_LABELS[style])
        for bar, value in zip(bars, ys):
            if value:
                ax.text(
                    bar.get_x() + bar.get_width() / 2,
                    bar.get_height(),
                    f"{value:,}",
                    ha="center", va="bottom", fontsize=8,
                )

    ax.set_xticks(xs, scenarios, rotation=20, ha="right")
    ax.set_ylabel("Total body executions")
    ax.set_title("Body executions per scenario, lower is better")
    ax.legend()
    ax.grid(axis="y", alpha=0.3)
    fig.tight_layout()
    out_path = out / "totals_by_scenario.png"
    fig.savefig(out_path, dpi=160)
    plt.close(fig)
    return out_path


def chart_per_view(results: list[dict], out: Path) -> list[Path]:
    by_scenario: dict[str, list[dict]] = defaultdict(list)
    for r in results:
        by_scenario[f"{r['surface']}/{r['scenario']}"].append(r)

    written: list[Path] = []
    for scenario, rows in by_scenario.items():
        if len(rows) < 2:
            continue
        view_keys = sorted({k for r in rows for k in r["counts"].keys()})
        fig, ax = plt.subplots(figsize=(max(8, len(view_keys) * 0.5), 4.5))
        width = 0.38
        xs = list(range(len(view_keys)))
        for i, style in enumerate(STYLE_ORDER):
            row = next((r for r in rows if r["style"] == style), None)
            counts = (row or {}).get("counts", {})
            ys = [counts.get(k, 0) for k in view_keys]
            offset = (i - 0.5) * width
            ax.bar([x + offset for x in xs], ys, width=width, label=STYLE_LABELS[style])
        ax.set_xticks(xs, view_keys, rotation=60, ha="right", fontsize=8)
        ax.set_ylabel("Body executions")
        ax.set_title(f"Per-view body count — {scenario}")
        ax.legend()
        ax.grid(axis="y", alpha=0.3)
        fig.tight_layout()
        safe = scenario.replace("/", "_")
        out_path = out / f"counts_by_view_{safe}.png"
        fig.savefig(out_path, dpi=160)
        plt.close(fig)
        written.append(out_path)
    return written


def write_summary_table(results: list[dict], out: Path) -> Path:
    lines = ["| Scenario | @ViewBuilder | Nested Struct | Δ |",
             "|----------|--------------:|---------------:|---:|"]
    by_scenario: dict[str, dict[str, int]] = defaultdict(dict)
    for r in results:
        by_scenario[f"{r['surface']}/{r['scenario']}"][r["style"]] = r["total_body_runs"]
    for scenario in sorted(by_scenario):
        vb = by_scenario[scenario].get("viewBuilder", 0)
        ns = by_scenario[scenario].get("nestedStruct", 0)
        delta = "—" if not vb else f"{(ns - vb) / vb * 100:+.1f}%"
        lines.append(f"| `{scenario}` | {vb:,} | {ns:,} | {delta} |")
    out_path = out / "summary_table.md"
    out_path.write_text("\n".join(lines) + "\n")
    return out_path


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--results", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    out = Path(args.out).expanduser().resolve()
    out.mkdir(parents=True, exist_ok=True)
    results = load_results(Path(args.results).expanduser().resolve())

    chart_totals(results, out)
    chart_per_view(results, out)
    write_summary_table(results, out)
    print(f"charts written to: {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
