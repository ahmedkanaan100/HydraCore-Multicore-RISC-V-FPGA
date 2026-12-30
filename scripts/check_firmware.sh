#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for tool in clang ld.lld llvm-objcopy python3; do
  command -v "$tool" >/dev/null || { echo "Missing $tool; install LLVM and LLD (optional firmware toolchain check)." >&2; exit 2; }
done
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for base in 0 4 16; do
  clang --target=riscv32 -march=rv32i -mabi=ilp32 -DBASE="$base" -c firmware/asm/benchmark.S -o "$tmp/benchmark.o"
  ld.lld -m elf32lriscv --no-relax -Ttext=0 -e _start "$tmp/benchmark.o" -o "$tmp/benchmark.elf"
  llvm-objcopy -O binary --only-section=.text "$tmp/benchmark.elf" "$tmp/benchmark.bin"
  python3 -B - "$tmp/benchmark.bin" "firmware/mem/base_$base.mem" "$base" <<'PY'
import struct,sys
from pathlib import Path
binary=Path(sys.argv[1]).read_bytes()
actual=list(struct.unpack('<'+'I'*(len(binary)//4), binary))
expected=[int(x,16) for x in Path(sys.argv[2]).read_text().split()]
assert actual==expected,(actual,expected)
print(f'ASSEMBLY MACHINE CODE: PASS base={sys.argv[3]} ({len(actual)} words)')
PY
done
