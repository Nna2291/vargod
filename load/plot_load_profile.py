#!/usr/bin/env python3
"""Plot achieved request rate and p95 latency from a k6 time-series CSV."""
import argparse
import csv
from datetime import datetime
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.dates as mdates
import matplotlib.pyplot as plt


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--timeseries", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--target-rps", type=float, required=True)
    parser.add_argument("--bucket-seconds", type=float, default=5)
    parser.add_argument("--title", default="Load profile")
    args = parser.parse_args()

    with args.timeseries.open(encoding="utf-8") as stream:
        rows = list(csv.DictReader(stream))
    times = [datetime.fromisoformat(row["time_utc"]) for row in rows]
    actual_rps = [int(row["request_count"]) / args.bucket_seconds for row in rows]
    p95 = [float(row["p95_ms"]) if row["p95_ms"] else float("nan") for row in rows]

    args.output.parent.mkdir(parents=True, exist_ok=True)
    figure, axes = plt.subplots(2, 1, figsize=(12, 7), sharex=True)
    axes[0].plot(times, actual_rps, color="#287271", marker="o", markersize=3, linewidth=1.4, label="Achieved HTTP RPS")
    axes[0].axhline(args.target_rps, color="#c1121f", linestyle="--", linewidth=1.2, label=f"Target {args.target_rps:g} RPS")
    axes[0].set_ylabel("Requests / second")
    axes[0].legend(loc="upper left")
    axes[0].grid(alpha=0.25)

    axes[1].plot(times, p95, color="#24527a", marker="o", markersize=3, linewidth=1.4, label="p95 latency")
    axes[1].axhline(500, color="#c1121f", linestyle="--", linewidth=1.2, label="500 ms degradation criterion")
    axes[1].set_ylabel("p95, ms")
    axes[1].set_xlabel("Time (UTC)")
    axes[1].legend(loc="upper left")
    axes[1].grid(alpha=0.25)
    axes[1].xaxis.set_major_formatter(mdates.DateFormatter("%H:%M:%S"))
    figure.suptitle(args.title)
    figure.tight_layout()
    figure.savefig(args.output, dpi=160)
    print(f"Wrote {args.output}")


if __name__ == "__main__":
    main()
