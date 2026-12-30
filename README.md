# HydraCore · Coherent Multicore RISC-V FPGA

**[Ahmad Kanaan](https://github.com/ahmedkanaan100) & [Khaled Kanaan](https://github.com/kkanaan-gif) — equal co-developers** · Computer Engineering, Toronto Metropolitan University

![RTL](https://img.shields.io/badge/RTL-Verilog-15566d) ![FPGA](https://img.shields.io/badge/FPGA-Spartan--3E-24426a) ![Clock](https://img.shields.io/badge/Clock-50_MHz-09786a) ![Coherence](https://img.shields.io/badge/Coherence-MSI-7156a2)

HydraCore is a two-core RISC-V-oriented SoC implemented in Verilog on a Spartan-3E FPGA. Each processor has a private L1 data cache. A shared controller keeps the caches coherent, arbitrates memory requests and counts real hardware events. The demo runs the same counter workload twice, showing how moving two independent variables onto separate cache lines reduces execution cycles by **57.73% (2.37× speedup)** without changing clock frequency or the amount of work.

**[▶ Watch the hardware demo on YouTube](https://youtu.be/dkzwlg7HtnM)** · [Try the recorded dashboard](#try-it-without-a-board) · [Review the measurements](docs/VALIDATION.md) · [Build on hardware](docs/ISE_LAB.md)

[![HydraCore running on the FPGA between the hardware-driven VGA screen and the browser telemetry dashboard](assets/hardware.jpg)](https://youtu.be/dkzwlg7HtnM)

## Why does moving a counter make the processor system faster?

Both cores increment independent 32-bit counters 128 times. Core 0 always accesses `0x000`. In false-sharing mode, core 1 accesses `0x004`, in the same 16-byte cache line. Even though the words differ, each core's write can invalidate its peer's entire line; a dirty owner must write back before the other core refills. In padded mode, core 1 accesses `0x010`, on a separate line. The same instructions execute and both counters finish at 128, but unnecessary coherence traffic disappears.

Press **RUN FALSE SHARING** or **FIX FALSE SHARING / RESTART** in the live browser, or press EAST on the board to toggle. The hardware reruns the benchmark and updates the independently rendered VGA display and UART counters. See the [false-sharing photo](assets/false-sharing.jpg) and [padded photo](assets/padded.jpg).

## Results

The exact counters below were reported by **v0.1.3 ISim** and independently observed in the **v0.1.2 physical UART capture**. The final v0.1.3 VGA photos confirm both modes and the final full-system photo confirms padded-mode UART. See [validation](docs/VALIDATION.md) for the distinction between versions.

| Measurement | False sharing | Padded | Change |
|---|---:|---:|---:|
| Execution cycles | 5,521 | 2,334 | **2.37× speedup** |
| Time at 50 MHz | 110.42 µs | 46.68 µs | −57.73% |
| Cache hits / misses | 255 / 257 | 510 / 2 | −99.22% misses |
| Invalidations | 256 | 0 | −100% |
| Dirty writebacks | 255 | 0 | −100% |
| Fabric busy cycles | 4,997 | 1,556 | −68.86% |
| Aggregate IPC | 0.2329 | 0.5510 | |
| Retired per core | 643 | 643 | Same work |
| Results (core 0 / core 1) | 128 / 128 | 128 / 128 | Same output |

Cycle times are calculated from the nominal clock, excluding RAM initialization and host overhead. The physical capture contains 12,107 snapshots of completed runs, not independent executions. The dashboard shows snapshots of address 0x000's cache states, not a cycle-by-cycle trace.

## Architecture

```mermaid
flowchart TD
    H[Host browser / Python] <-->|UART 115200 8N1| T[Command RX and telemetry TX]
    T --> R[Mode select and reset]
    R --> P0[Core 0 program ROM]
    R --> P1[Core 1 program ROM]
    P0 --> C0[32-bit multicycle RISC-V core 0]
    P1 --> C1[32-bit multicycle RISC-V core 1]
    subgraph F[Central blocking MSI fabric]
      L0[Private L1 data cache 0: 8 x 16 B]
      L1[Private L1 data cache 1: 8 x 16 B]
      A[Round-robin arbiter / snoop / writeback FSM]
      L0 <-->|Ownership / data| A
      L1 <-->|Ownership / data| A
    end
    C0 <-->|Blocking requests| L0
    C1 <-->|Blocking requests| L1
    A <-->|Shared data| M[4 KiB block RAM]
    C0 --> K[Hardware counters and states]
    C1 --> K
    A --> K
    K --> T
    K --> V[RGB888 VGA: 640 x 480]
```

Each core is an in-order, multicycle RV32I-oriented execution engine with 32 integer registers and a separate fixed program ROM. The private data caches are direct mapped, 128 bytes each, write-back, with 16-byte lines. A single centralized controller serializes accesses (including hits), grants simultaneous requests round-robin, snoops the peer, writes dirty data back and changes Modified/Shared/Invalid ownership before responding. Shared data RAM is 4 KiB. See [architecture details](docs/ARCHITECTURE.md) and [UART/VGA format](docs/TELEMETRY.md).

The prototype implements an instruction subset, not certified full RV32I or a pipelined general-purpose CPU. No OS, DDR controller, trace FIFO or complete event trace is claimed.

## FPGA utilization and post-route timing (v0.1.3)

| Resource / timing | Result |
|---|---|
| Device | XC3S500E-FG320-5 |
| Occupied slices | 3,043 / 4,656 (65.36%) |
| Total mapped LUTs | 5,380 / 9,312 (57.77%) |
| Flip-flops | 1,571 / 9,312 |
| Block RAM | 2 / 20 |
| IOBs | 33 / 232, all LOCed |
| 50 MHz constraint | +0.739 ns setup · +0.806 ns hold |
| Timing score / unrouted | 0 / 0 |

[Implementation console](evidence/implementation/v0.1.3-implementation.txt) · [Synthesis report](evidence/implementation/v0.1.3-xst.txt). The 20 ns internal constraint is met; this is not external DAC timing signoff.

## Files worth reading first

| File | Why it matters |
|---|---|
| [`rtl/cache/hydra_msi.v`](rtl/cache/hydra_msi.v) | MSI protocol, round-robin arbitration, distributed cache RAM and synchronous BRAM template |
| [`rtl/cpu/rv32_core.v`](rtl/cpu/rv32_core.v) | Instruction decode, register file and blocking execution |
| [`rtl/soc/hydracore_soc.v`](rtl/soc/hydracore_soc.v) | Dual-core integration and cycle measurement |
| [`rtl/memory/hydra_program.v`](rtl/memory/hydra_program.v) / [`firmware/asm/benchmark.S`](firmware/asm/benchmark.S) | Embedded workload and readable assembly |
| [`tb/unit/hydra_msi_tb.v`](tb/unit/hydra_msi_tb.v) / [`tb/system/hydracore_soc_tb.v`](tb/system/hydracore_soc_tb.v) | Coherence, reference memory, both workloads and no simultaneous Modified copies |
| [`rtl/video/hydra_vga.v`](rtl/video/hydra_vga.v) / [`tb/unit/hydra_vga_tb.v`](tb/unit/hydra_vga_tb.v) | VGA numerical rendering and independent glyph checks |
| [`dashboard/host/dashboard.py`](dashboard/host/dashboard.py) | Serial framing and live local-only controls |

## Try it without a board

With Python 3 (standard library only) on macOS or Linux, from this repository's root:

```sh
python3 -B dashboard/host/replay.py --check
python3 -B dashboard/host/replay.py
```

Open `http://127.0.0.1:8765/`. The viewer is explicitly labelled **RECORDED v0.1.2**. Its buttons select the recorded completed snapshot for each mode; they do not execute a simulation or send FPGA commands. Stop with Ctrl-C.

## Verify the design

On macOS with Homebrew: `brew install icarus-verilog python` (if needed). On Debian/Ubuntu: `sudo apt install iverilog python3`. Run from repository root:

```sh
python3 -B scripts/check_bundle.py
python3 -B model/check_reference.py
python3 -B scripts/check_measurements.py
bash scripts/regress_iverilog.sh
```

The lab's six v0.1.3 ISim tests passed: CPU, MSI, integrated SoC, UART, telemetry and VGA (1,941 sampled pixels over three frames). The regression runner expects every PASS marker and checks both benchmark modes exactly. [Verification notes](docs/VERIFICATION.md) explain test scope. Fresh Icarus execution requires Icarus; see the release package's clean-checkout report for actual packaging-time checks.

## Run on hardware

Use [the ISE 13.4 hardware guide](docs/ISE_LAB.md), [`scripts/design_sources.txt`](scripts/design_sources.txt) and the board-specific [`constraints/hydracore_top.ucf`](constraints/hydracore_top.ucf). Generate the bitstream locally; do not apply this RGB888 external-DAC pinout to an incompatible board. On a supported Linux serial host, after programming:

```sh
python3 -B dashboard/host/dashboard.py --port /dev/ttyS0 --csv hydra_telemetry.csv
```

Open `http://127.0.0.1:8765/`; select the actual detected serial port if different. No board is needed for replay or the Python checks.

## Project credits

Ahmad Kanaan and Khaled Kanaan contributed equally to HydraCore. v0.1.3 identifies the final lab RTL; the release includes a reconstructed source snapshot and selected evidence, with public documentation and reproduction helpers added. No open-source license has been selected in this release.

Related projects · [PixelCore-X — FPGA Mini GPU](https://github.com/ahmedkanaan100/PixelCore-X-FPGA-Mini-GPU) · [TensorCore — FPGA AI Accelerator](https://github.com/ahmedkanaan100/TensorCore-FPGA-AI-Accelerator)
