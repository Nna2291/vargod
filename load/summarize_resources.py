#!/usr/bin/env python3
"""Convert collect-resources.sh CSV into component min/max/median summary JSON and plots."""
import csv, json, re, statistics, sys
from collections import defaultdict
from datetime import datetime
from pathlib import Path
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

src = Path(sys.argv[1] if len(sys.argv) > 1 else 'load-results/docker-stats.csv')
out = src.parent
def number(value):
    return float(re.sub(r'[^0-9.]', '', value or '0'))
def memory_mib(value):
    n = number(value)
    if 'GiB' in value: return n * 1024
    if 'KiB' in value: return n / 1024
    if 'B' in value and 'MiB' not in value: return n / (1024*1024)
    return n

def bytes_value(value):
    match = re.fullmatch(r'([0-9.]+)\s*([KMGT]?i?B)?', value.strip(), re.IGNORECASE)
    n = float(match.group(1))
    unit = (match.group(2) or 'B').upper()
    return n * {'B': 1, 'KB': 1000, 'MB': 1000**2, 'GB': 1000**3, 'TB': 1000**4,
                'KIB': 1024, 'MIB': 1024**2, 'GIB': 1024**3, 'TIB': 1024**4}.get(unit, 1)

series = defaultdict(lambda: {'time': [], 'cpu': [], 'ram': [], 'read': [], 'write': []})
with src.open() as stream:
    for row in csv.DictReader(stream):
        if row['container'] in ('', '--'):
            continue
        s = series[row['container']]
        s['time'].append(datetime.fromisoformat(row['time'].replace('Z', '+00:00')))
        s['cpu'].append(number(row['cpu_pct']))
        s['ram'].append(memory_mib(row['memory_usage']))
        read, write = (part.strip() for part in row['block_io'].split('/', 1))
        s['read'].append(bytes_value(read))
        s['write'].append(bytes_value(write))

summary = {}
for name, s in series.items():
    summary[name] = {}
    for field in ('cpu', 'ram', 'read', 'write'):
        values = s[field]
        summary[name][field] = {'min': min(values), 'max': max(values), 'median': statistics.median(values)}
    plt.plot(s['time'], s['cpu'], label=name)
plt.ylabel('CPU %'); plt.xlabel('Время UTC'); plt.title('Использование CPU'); plt.legend(); plt.tight_layout(); plt.savefig(out / 'cpu.png'); plt.close()
for name, s in series.items(): plt.plot(s['time'], s['ram'], label=name)
plt.ylabel('RAM MiB'); plt.xlabel('Время UTC'); plt.title('Использование памяти'); plt.legend(); plt.tight_layout(); plt.savefig(out / 'memory.png')
plt.close()
for name, s in series.items():
    plt.plot(s['time'], s['read'], label=f'{name} read')
    plt.plot(s['time'], s['write'], label=f'{name} write', linestyle='--')
plt.ylabel('Disk I/O cumulative bytes'); plt.xlabel('Время UTC'); plt.title('Чтение/запись диска'); plt.legend(fontsize='x-small'); plt.tight_layout(); plt.savefig(out / 'disk-io.png')
(out / 'resources-summary.json').write_text(json.dumps(summary, indent=2, ensure_ascii=False) + '\n')
print(json.dumps(summary, indent=2))
