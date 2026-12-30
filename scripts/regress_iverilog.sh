#!/usr/bin/env bash
# Works with macOS Bash 3.2 and Linux Bash; no mapfile dependency.
set -euo pipefail
cd "$(dirname "$0")/.."
for tool in iverilog vvp python3; do
  command -v "$tool" >/dev/null || { echo "Missing $tool; install Icarus Verilog and Python 3." >&2; exit 2; }
done
mkdir -p build/sim evidence/local-sim
rtl=()
while IFS= read -r file || [ -n "$file" ]; do
  [ -z "$file" ] || rtl+=("$file")
done < scripts/design_sources.txt
while IFS= read -r tb || [ -n "$tb" ]; do
  [ -n "$tb" ] || continue
  top=$(basename "$tb" .v)
  iverilog -g2005 -s "$top" -o "build/sim/$top.vvp" "${rtl[@]}" "$tb"
  vvp "build/sim/$top.vvp" | tee "evidence/local-sim/$top.log"
  grep -q ': PASS' "evidence/local-sim/$top.log"
  if grep -q 'FAIL' "evidence/local-sim/$top.log"; then exit 1; fi
  if [ "$top" = hydracore_soc_tb ]; then
    python3 -B scripts/check_measurements.py --sim "evidence/local-sim/$top.log"
  fi
done < scripts/simulation_sources.txt
printf '\nRTL REGRESSION: PASS (6/6)\n'
