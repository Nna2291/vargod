#!/usr/bin/env python3
"""Join k6 latency/RPS and docker-stats resource summaries for LR6."""
import argparse
import csv
import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def metric(summary, name, key):
    values = summary.get("metrics", {}).get(name, {})
    if key in values:
        return values[key]
    aliases = {"p(50)": "med", "rate": "value"}
    if key in aliases and aliases[key] in values:
        return values[aliases[key]]
    values = values.get("values", {})
    return values.get(key, values.get(aliases.get(key, "")))


def api_stats(resources):
    for name, values in resources.items():
        if name == "api" or "-api-" in name:
            return name, values
    return "api (missing)", {"cpu": {}, "ram": {}}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    rows = []
    for scenario in ("baseline", "tracing", "verbose-logging"):
        k6_path = args.input / f"{scenario}.json"
        resource_path = args.input / scenario / "resources-summary.json"
        if not k6_path.exists() or not resource_path.exists():
            raise SystemExit(f"Missing artifacts for {scenario}: expected {k6_path} and {resource_path}")
        k6 = read_json(k6_path)
        resources = read_json(resource_path)
        container, api = api_stats(resources)
        rows.append({
            "scenario": scenario,
            "requests_per_second": metric(k6, "http_reqs", "rate"),
            "failed_request_rate": metric(k6, "http_req_failed", "rate"),
            "p50_ms": metric(k6, "http_req_duration", "p(50)"),
            "p95_ms": metric(k6, "http_req_duration", "p(95)"),
            "p99_ms": metric(k6, "http_req_duration", "p(99)"),
            "dropped_iterations": metric(k6, "dropped_iterations", "count") or 0,
            "api_container": container,
            "api_cpu_min_pct": api.get("cpu", {}).get("min"),
            "api_cpu_median_pct": api.get("cpu", {}).get("median"),
            "api_cpu_max_pct": api.get("cpu", {}).get("max"),
            "api_ram_min_mib": api.get("ram", {}).get("min"),
            "api_ram_median_mib": api.get("ram", {}).get("median"),
            "api_ram_max_mib": api.get("ram", {}).get("max"),
        })
    csv_path = args.output / "lr6-comparison.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)

    labels = [row["scenario"] for row in rows]
    figure, axes = plt.subplots(2, 2, figsize=(11, 7))
    charts = (
        ("p95_ms", "API latency p95 (ms)"),
        ("api_cpu_median_pct", "API CPU median (%)"),
        ("api_ram_median_mib", "API RAM median (MiB)"),
        ("requests_per_second", "Achieved RPS"),
    )
    for axis, (key, title) in zip(axes.flat, charts):
        values = [row[key] or 0 for row in rows]
        axis.bar(labels, values, color=["#476582", "#4c956c", "#bc6c25"])
        axis.set_title(title)
        axis.tick_params(axis="x", rotation=15)
        axis.grid(axis="y", alpha=0.25)
    figure.suptitle("LR6: baseline vs tracing vs verbose logging")
    figure.tight_layout()
    figure.savefig(args.output / "lr6-comparison.png", dpi=160)
    print(f"Wrote {csv_path} and {args.output / 'lr6-comparison.png'}")


if __name__ == "__main__":
    main()
