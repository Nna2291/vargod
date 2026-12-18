#!/usr/bin/env python3
"""LR3 microbenchmark: stdlib json vs orjson, flat and balanced nested payloads."""
import json
import os
import statistics
import time
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import orjson

N = int(os.getenv("ITERATIONS", "1000"))
WARMUP = int(os.getenv("WARMUP", "200"))
OUT = Path(os.getenv("OUT_DIR", "benchmark-results"))
OUT.mkdir(parents=True, exist_ok=True)

flat = {f"v{i:03d}": i for i in range(100)}
def balanced(values):
    # 4 × 5 × 5 leaves gives exactly 100 values with three balanced branch levels.
    if len(values) == 1:
        return values[0]
    groups = 4 if len(values) == 100 else 5
    size = len(values) // groups
    return {f"branch{i}": balanced(values[i * size:(i + 1) * size]) for i in range(groups)}
nested = {"level1": {"root": balanced(list(range(100)))}}
payloads = {"flat-100": flat, "balanced-100-depth-5": nested}
ops = {
    "stdlib-json": (lambda obj: json.dumps(obj, separators=(",", ":")).encode(), lambda raw: json.loads(raw)),
    "orjson": (lambda obj: orjson.dumps(obj), lambda raw: orjson.loads(raw)),
}

def flatten_numbers(obj):
    if isinstance(obj, dict):
        return sum((flatten_numbers(v) for v in obj.values()), [])
    return [obj] if isinstance(obj, (int, float)) else []

assert len(flatten_numbers(flat)) == 100
assert len(flatten_numbers(nested)) == 100
def max_map_depth(obj):
    return 1 + max((max_map_depth(v) for v in obj.values()), default=0) if isinstance(obj, dict) else 0
assert max_map_depth(nested) == 5, max_map_depth(nested)

def percentile(xs, p):
    return sorted(xs)[round((len(xs) - 1) * p)]

results = []
suite_started = time.perf_counter()
for data_name, obj in payloads.items():
    for lib_name, (encode, decode) in ops.items():
        encoded = encode(obj)
        for operation, fn, arg in (("serialize", encode, obj), ("deserialize", decode, encoded)):
            for _ in range(WARMUP):
                fn(arg)
            samples = []
            for _ in range(N):
                start = time.perf_counter_ns()
                fn(arg)
                samples.append(time.perf_counter_ns() - start)
            results.append((data_name, lib_name, operation, samples))

clock_costs = []
for _ in range(1000):
    start = time.perf_counter_ns()
    pass
    clock_costs.append(time.perf_counter_ns() - start)
clock_overhead = percentile(clock_costs, .5)
suite_seconds = time.perf_counter() - suite_started

with (OUT / "results.csv").open("w") as f:
    f.write("data,library,operation,n,warmup,p50_ns,p75_ns,p90_ns,p95_ns,p99_ns,mean_ns,stdev_ns,empty_timer_median_ns,suite_seconds\n")
    for data, lib, op, xs in results:
        f.write(f"{data},{lib},{op},{N},{WARMUP},{percentile(xs,.5)},{percentile(xs,.75)},{percentile(xs,.9)},{percentile(xs,.95)},{percentile(xs,.99)},{statistics.mean(xs):.1f},{statistics.stdev(xs):.1f},{clock_overhead},{suite_seconds:.6f}\n")

for data, lib, op, xs in results:
    plt.plot(range(1, len(xs)+1), xs, label=f"{lib} {op}", alpha=.8)
plt.xlabel("Измерение"); plt.ylabel("Задержка, ns"); plt.title("Задержка по времени")
plt.legend(); plt.tight_layout(); plt.savefig(OUT / "latency-time.png"); plt.close()

for data, lib, op, xs in results:
    plt.hist(xs, bins=40, alpha=.35, label=f"{data} / {lib} / {op}")
plt.xlabel("Задержка, ns"); plt.ylabel("Число измерений"); plt.title("Гистограмма задержек")
plt.legend(fontsize="x-small"); plt.tight_layout(); plt.savefig(OUT / "latency-histogram.png"); plt.close()

for data, lib, op, xs in results:
    ordered = sorted(xs)
    y = [(i + 1) / len(ordered) for i in range(len(ordered))]
    plt.plot(ordered, y, label=f"{data} / {lib} / {op}")
plt.xlabel("Задержка, ns"); plt.ylabel("Доля измерений ≤ x"); plt.title("Распределение по перцентилям (ECDF)")
plt.legend(fontsize="x-small"); plt.tight_layout(); plt.savefig(OUT / "latency-percentiles.png")
print(f"Saved {len(results)} cases × {N} measured operations (+{WARMUP} warmup/case) in {OUT}; suite={suite_seconds:.3f}s, teardown=report rendering excluded, empty timer median={clock_overhead} ns")
