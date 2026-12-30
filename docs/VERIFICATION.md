# Verification

The [lab transcript](../evidence/simulation/v0.1.3-isim.txt) records all six v0.1.3 ISim passes. Run the same testbench sources locally using Icarus (Verilog 2005 mode) or the [ISE flow](ISE_LAB.md).

```sh
python3 -B scripts/check_bundle.py
python3 -B model/check_reference.py
python3 -B scripts/check_measurements.py
bash scripts/regress_iverilog.sh
```

- CPU: directed arithmetic, signed/unsigned comparisons, shifts, byte/halfword memory and JAL; benchmark adds branch and load/store loop. No complete ISA certification.
- MSI: M/I to S/S to I/M, dirty eviction, masked write, 256 seeded requests with reference memory and readback. SoC test checks that two caches never simultaneously hold the same tag/index Modified during the benchmark.
- SoC: both workloads, coherent final memory contents, 643 retired instructions and result 128 per core, 512 accesses, relative cycle improvement. The portable regression additionally checks the printed counters exactly against the lab baseline.
- UART: four-byte loopback; telemetry: 56-byte frame, flags, selected fields, framing and checksum.
- VGA: three frames, full sync checks, 1,941 sampled RGB checks including each hex glyph and both benchmark modes.

The Python model independently interprets the actual ROM workload (bases 0, 4 and 16) and exercises valid/corrupt host frames. The CSV checker compares every captured snapshot to both reported simulation modes. They do not simulate the RTL. The tests do not establish exhaustive coherence, ISA conformance, UVM or formal/coverage closure. Further tests should cover simultaneous random traffic, fairness, reset in every FSM state, and broader instruction sequences.

The release wrapper includes a separate clean-checkout test report; the simulator runs in this repository's evidence are historical lab runs. See [validation](VALIDATION.md) for evidence provenance and hardware limitations.

Optional independent assembly-byte comparison (LLVM Clang with RISC-V target, LLD, llvm-objcopy): `bash scripts/check_firmware.sh`. This checks all three firmware images against the readable assembly, not processor behavior.
