#!/usr/bin/env python3
"""Join k6 JSON-stream request metrics with Docker Stats and draw time-series plots."""
import argparse
import csv
import gzip
import json
import math
import re
import statistics
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.dates as mdates
import matplotlib.pyplot as plt


def parse_time(value):
    return datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(timezone.utc)


def number(value):
    return float(re.sub(r"[^0-9.]", "", value or "0"))


def memory_mib(value):
    n = number(value)
    if "GiB" in value:
        return n * 1024
    if "KiB" in value:
        return n / 1024
    if "B" in value and "MiB" not in value:
        return n / (1024 * 1024)
    return n


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--k6-json", type=Path, required=True)
    parser.add_argument("--resources-csv", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--bucket-seconds", type=int, default=5)
    parser.add_argument("--title", default="LR4 load profile")
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)

    buckets = defaultdict(lambda: {"durations": [], "requests": 0, "failures": 0, "checks": 0, "check_failures": 0, "dropped_iterations": 0})
    bucket_size = args.bucket_seconds
    open_stream = gzip.open if args.k6_json.suffix == ".gz" else open
    with open_stream(args.k6_json, "rt", encoding="utf-8") as stream:
        for line in stream:
            try:
                point = json.loads(line)
                data = point.get("data", {})
                metric = point.get("metric", data.get("metric"))
                timestamp = data.get("time")
                if not timestamp or metric not in {"http_req_duration", "http_reqs", "http_req_failed", "checks", "dropped_iterations"}:
                    continue
                epoch = parse_time(timestamp).timestamp()
                bucket = int(epoch // bucket_size) * bucket_size
                value = float(data.get("value", 0))
                if metric == "http_req_duration":
                    buckets[bucket]["durations"].append(value)
                elif metric == "http_reqs":
                    buckets[bucket]["requests"] += 1
                elif metric == "http_req_failed":
                    buckets[bucket]["failures"] += int(value > 0)
                elif metric == "checks":
                    buckets[bucket]["checks"] += 1
                    buckets[bucket]["check_failures"] += int(value == 0)
                elif metric == "dropped_iterations":
                    buckets[bucket]["dropped_iterations"] += int(value)
            except (json.JSONDecodeError, TypeError, ValueError):
                continue

    resources = defaultdict(lambda: {"cpu": [], "ram": []})
    with args.resources_csv.open(encoding="utf-8") as stream:
        for row in csv.DictReader(stream):
            name = row.get("container", "")
            if "api" not in name or name in {"", "--"}:
                continue
            epoch = parse_time(row["time"]).timestamp()
            bucket = int(epoch // bucket_size) * bucket_size
            resources[bucket]["cpu"].append(number(row["cpu_pct"]))
            resources[bucket]["ram"].append(memory_mib(row["memory_usage"]))

    rows = []
    bucket_range = range(min(buckets), max(buckets) + bucket_size, bucket_size)
    empty_bucket = {"durations": [], "requests": 0, "failures": 0, "checks": 0, "check_failures": 0, "dropped_iterations": 0}
    for bucket in bucket_range:
        current = buckets.get(bucket, empty_bucket)
        durations = sorted(current["durations"])
        p95 = durations[min(len(durations) - 1, math.ceil(len(durations) * 0.95) - 1)] if durations else ""
        values = resources.get(bucket, {"cpu": [], "ram": []})
        rows.append({
            "time_utc": datetime.fromtimestamp(bucket, timezone.utc).isoformat(),
            "request_count": current["requests"],
            "p95_ms": round(p95, 3) if p95 != "" else "",
            "error_rate_pct": round(100 * current["failures"] / max(1, current["requests"]), 4),
            "check_failure_rate_pct": round(100 * current["check_failures"] / max(1, current["checks"]), 4),
            "dropped_iterations": current["dropped_iterations"],
            "api_cpu_pct": round(statistics.median(values["cpu"]), 3) if values["cpu"] else "",
            "api_ram_mib": round(statistics.median(values["ram"]), 3) if values["ram"] else "",
        })

    if not rows:
        raise SystemExit("No http_req_duration points found in the k6 JSON stream")
    csv_path = args.output_dir / "load-timeseries.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)

    times = [datetime.fromisoformat(row["time_utc"]) for row in rows]
    p95 = [float(row["p95_ms"]) if row["p95_ms"] != "" else math.nan for row in rows]
    errors = [float(row["error_rate_pct"]) for row in rows]
    figure, axes = plt.subplots(3, 1, figsize=(12, 9), sharex=True)
    p95_segments = []
    segment = []
    for timestamp, value in zip(times, p95):
        if math.isnan(value):
            if segment:
                p95_segments.append(segment)
                segment = []
        else:
            if segment and (timestamp - segment[-1][0]).total_seconds() > bucket_size + 1:
                p95_segments.append(segment)
                segment = []
            segment.append((timestamp, value))
    if segment:
        p95_segments.append(segment)
    for index, segment in enumerate(p95_segments):
        axes[0].plot(
            [point[0] for point in segment],
            [point[1] for point in segment],
            color="#24527a",
            linewidth=1.5,
            marker="o",
            markersize=2.5,
            label="p95 latency" if index == 0 else None,
        )
    max_p95 = max(p95, default=0)
    passing_bins = sum(value < 500 for value in p95)
    if max_p95 >= 400:
        axes[0].axhline(500, color="#c1121f", linestyle="--", linewidth=1, label="500 ms criterion")
        if max_p95 > 5000:
            positive_p95 = [value for value in p95 if not math.isnan(value) and value > 0]
            axes[0].set_yscale("log")
            axes[0].set_ylim(bottom=max(0.1, min(positive_p95, default=1) * 0.75), top=max_p95 * 1.15)
        else:
            axes[0].set_ylim(bottom=0, top=max(550, max_p95 * 1.15))
    else:
        axes[0].set_ylim(bottom=0, top=max(5, max_p95 * 1.25))
    axes[0].text(
        0.99,
        0.95,
        f"criterion: p95 < 500 ms; {passing_bins}/{len(p95)} bins passed",
        ha="right",
        va="top",
        transform=axes[0].transAxes,
        fontsize=9,
    )
    axes[0].set_ylabel("p95, ms")
    axes[0].legend(loc="upper left")
    axes[0].grid(alpha=0.25)
    check_errors = [float(row["check_failure_rate_pct"]) for row in rows]
    axes[1].plot(times, errors, color="#bc6c25", linewidth=1.3, label="HTTP failed requests")
    axes[1].plot(times, check_errors, color="#6d597a", linewidth=1.3, label="failed checks")
    axes[1].set_ylabel("Errors, %")
    axes[1].set_ylim(bottom=0, top=max(1, max(errors + check_errors, default=0) * 1.25))
    axes[1].legend(loc="upper left")
    axes[1].grid(alpha=0.25)
    dropped = [int(row["dropped_iterations"]) for row in rows]
    axes[2].step(times, dropped, where="mid", color="#d00000", linewidth=1.3, label="dropped iterations / 5 s")
    axes[2].set_ylabel("Dropped iterations")
    axes[2].set_xlabel("Time (UTC)")
    axes[2].legend(loc="upper left")
    axes[2].grid(alpha=0.25)
    first_bad = next((i for i, row in enumerate(rows) if float(row["p95_ms"] or 0) >= 500 or float(row["error_rate_pct"]) > 0 or float(row["check_failure_rate_pct"]) > 0 or int(row["dropped_iterations"]) > 0), None)
    if first_bad is not None:
        axes[0].axvline(times[first_bad], color="#d00000", linestyle=":", linewidth=1.3, label="first overload indicator")
        axes[0].legend(loc="upper left")
    axes[2].xaxis.set_major_formatter(mdates.DateFormatter("%H:%M:%S", tz=timezone.utc))
    figure.suptitle(f"{args.title}: latency, errors and dropped iterations")
    figure.tight_layout()
    figure.savefig(args.output_dir / "latency-errors.png", dpi=160)
    plt.close(figure)

    cpu = [float(row["api_cpu_pct"]) if row["api_cpu_pct"] != "" else math.nan for row in rows]
    ram = [float(row["api_ram_mib"]) if row["api_ram_mib"] != "" else math.nan for row in rows]
    figure, axis = plt.subplots(figsize=(12, 5))
    axis.plot(times, cpu, color="#2a9d8f", label="API CPU")
    axis.set_ylabel("CPU, % of one core")
    axis.set_xlabel("Time (UTC)")
    axis.grid(alpha=0.25)
    if "saturation" in args.title.lower():
        axis.axhline(200, color="#c1121f", linestyle="--", linewidth=1, label="API limit: 2 CPU")
        axis.set_ylim(bottom=0, top=max(220, max(cpu, default=0) * 1.1))
    ram_axis = axis.twinx()
    ram_axis.plot(times, ram, color="#e76f51", label="API RAM")
    ram_axis.set_ylabel("RAM, MiB")
    axis.xaxis.set_major_formatter(mdates.DateFormatter("%H:%M:%S", tz=timezone.utc))
    lines, labels = axis.get_legend_handles_labels()
    lines2, labels2 = ram_axis.get_legend_handles_labels()
    axis.legend(lines + lines2, labels + labels2, loc="upper left")
    figure.suptitle(f"{args.title}: API CPU and memory")
    figure.tight_layout()
    figure.savefig(args.output_dir / "cpu-memory.png", dpi=160)
    print(f"Wrote {csv_path}, latency-errors.png and cpu-memory.png")


if __name__ == "__main__":
    main()
