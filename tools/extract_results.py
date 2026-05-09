#!/usr/bin/env python3
"""
Extract benchmark JSON attachments and performance metric CSVs from an
xcresult bundle and assemble them into the Results/ folder.

Usage:
    python3 tools/extract_results.py <path/to/Test.xcresult> [--out Results]

Produces:
    Results/results.json       -- list of body-count BenchmarkResult dicts
    Results/metrics/*.csv      -- raw XCTest performance metrics
    Results/metrics/manifest.json
    Results/attachments/       -- raw extracted attachments
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path


def run(*args: str) -> str:
    proc = subprocess.run(args, check=True, capture_output=True, text=True)
    return proc.stdout


def export_attachments(xcresult: Path, out_dir: Path) -> Path:
    out = out_dir / "attachments"
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True, exist_ok=True)
    run(
        "xcrun", "xcresulttool", "export", "attachments",
        "--path", str(xcresult),
        "--output-path", str(out),
    )
    return out


def export_metrics(xcresult: Path, out_dir: Path) -> Path:
    out = out_dir / "metrics"
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True, exist_ok=True)
    try:
        run(
            "xcrun", "xcresulttool", "export", "metrics",
            "--path", str(xcresult),
            "--output-path", str(out),
        )
    except subprocess.CalledProcessError as exc:
        # Metric export fails harmlessly if no perf tests ran; treat as soft.
        sys.stderr.write(f"note: no performance metrics exported ({exc.stderr.strip()})\n")
    return out


def assemble_results_json(attachments_dir: Path, out_path: Path) -> int:
    manifest_path = attachments_dir / "manifest.json"
    if not manifest_path.exists():
        sys.stderr.write(f"warning: no attachments manifest at {manifest_path}\n")
        return 0
    manifest = json.loads(manifest_path.read_text())
    results: list[dict] = []
    seen: set[str] = set()
    # Manifest schema (Xcode 26): a list of test entries, each with an
    # `attachments` list. Each attachment object exposes
    # `suggestedHumanReadableName` and `exportedFileName`.
    for entry in manifest:
        for att in entry.get("attachments", []):
            name = att.get("suggestedHumanReadableName") or att.get("name") or ""
            if not name.startswith("benchmark-"):
                continue
            file_name = att.get("exportedFileName") or att.get("fileName")
            if not file_name:
                continue
            payload_path = attachments_dir / file_name
            if not payload_path.exists():
                continue
            try:
                payload = json.loads(payload_path.read_text())
            except json.JSONDecodeError:
                continue
            key = f"{payload.get('style')}-{payload.get('surface')}-{payload.get('scenario')}"
            if key in seen:
                continue  # take the first attachment per (style, surface, scenario)
            seen.add(key)
            results.append(payload)
    results.sort(key=lambda r: (r.get("surface", ""), r.get("scenario", ""), r.get("style", "")))
    out_path.write_text(json.dumps(results, indent=2, sort_keys=True))
    return len(results)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("xcresult", help="Path to .xcresult bundle")
    parser.add_argument("--out", default="Results", help="Output directory (default: Results)")
    args = parser.parse_args()

    xcresult = Path(args.xcresult).expanduser().resolve()
    if not xcresult.exists():
        sys.stderr.write(f"error: xcresult bundle not found: {xcresult}\n")
        return 1

    out_dir = Path(args.out).expanduser().resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    attachments_dir = export_attachments(xcresult, out_dir)
    metrics_dir = export_metrics(xcresult, out_dir)

    results_json = out_dir / "results.json"
    n = assemble_results_json(attachments_dir, results_json)
    print(f"results.json: {results_json}  ({n} rows)")
    print(f"attachments:  {attachments_dir}")
    print(f"metrics:      {metrics_dir}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
