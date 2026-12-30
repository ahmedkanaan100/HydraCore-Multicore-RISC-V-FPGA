#!/usr/bin/env python3
"""Compare reported ISim workload counters against all recorded UART snapshots."""
import argparse
import collections
import csv
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIELDS = ('cycles', 'retired0', 'retired1', 'hits', 'misses', 'invalidations', 'writebacks', 'busy_cycles', 'result0', 'result1', 'fault')
EXPECTED = {0: (5521, 643, 643, 255, 257, 256, 255, 4997, 128, 128, 0),
            1: (2334, 643, 643, 510, 2, 0, 0, 1556, 128, 128, 0)}
SIM_FIELDS = ('CYCLES', 'RET0', 'RET1', 'HITS', 'MISSES', 'INVALIDATIONS', 'WRITEBACKS', 'BUSY', 'RESULT0', 'RESULT1', 'FAULT')

def verify_sim(path):
    text = path.read_text()
    rows = {}
    for line in text.splitlines():
        if line.startswith('MODE='):
            values = {k: int(v) for k, v in re.findall(r'(\w+)=\s*(\d+)', line)}
            mode = values['MODE']
            assert mode not in rows, 'duplicate mode'
            rows[mode] = tuple(values[k] for k in SIM_FIELDS)
    assert rows == EXPECTED, rows
    assert 'HYDRACORE SOC: PASS' in text and 'FAIL' not in text
    print('SIMULATION COUNTERS: PASS (both modes, 11 fields each incl. fault)')


def read_capture(path):
    counts = collections.Counter()
    first = {}
    previous = None
    transitions = 0
    t0 = last = None
    with path.open(newline='') as f:
        for row in csv.DictReader(f):
            mode = int(row['padded'])
            assert tuple(int(row[k]) for k in FIELDS) == EXPECTED[mode], row
            assert (int(row['initialized']), int(row['halted']), int(row['pc0']), int(row['pc1'])) == (1, 3, 28, 28), row
            assert (int(row['line0']), int(row['line1']), int(row['event'])) == ((0, 2, 4) if mode == 0 else (2, 0, 1)), row
            assert float(row['ipc']) == round(1286 / int(row['cycles']), 4), row
            assert float(row['bus_util_pct']) == round(100 * int(row['busy_cycles']) / int(row['cycles']), 2), row
            t = float(row.get('elapsed_s', row.get('host_time', 'nan')))
            assert t0 is None or t >= last, 'timestamps not monotonic'
            t0 = t if t0 is None else t0
            last = t
            transitions += previous is not None and previous != mode
            previous = mode
            counts[mode] += 1
            first.setdefault(mode, row)
    assert set(counts) == {0, 1}, counts
    return counts, transitions, last - t0, first


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--sim', type=Path, default=ROOT/'evidence/simulation/v0.1.3-isim.txt')
    p.add_argument('--csv', type=Path, default=ROOT/'evidence/hardware/v0.1.2-telemetry.csv')
    a = p.parse_args()
    verify_sim(a.sim)
    counts, changes, duration, _ = read_capture(a.csv)
    print(f'HARDWARE SNAPSHOTS: PASS ({sum(counts.values())} records; false sharing {counts[0]}; padded {counts[1]}; {changes} mode transitions; {duration:.3f} s; 0 recorded faults)')
    print('Cycle ratio %.6fx; cycle reduction %.5f%%; miss reduction %.5f%%' % (5521/2334, 100*(1-2334/5521), 100*(1-2/257)))
    print('Snapshots are not independent executions or a cycle-by-cycle trace.')

if __name__ == '__main__':
    main()
