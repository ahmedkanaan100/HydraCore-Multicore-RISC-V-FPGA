# ISE 13.4 lab workflow
## 1. Create an ISE project
Use Xilinx ISE 13.4 on a supported lab Linux installation (not native modern macOS). From the checked-out repository, create a new project named `HydraCore` under `build/ise/`. Choose HDL, Spartan3E, XC3S500E, FG320, speed grade -5, XST, ISim, Verilog. Do not reuse an unrelated project. The project file is generated locally and is not included in the release.

## 2. Add all design sources
Project > Add Source (not New Source), select the following files, keeping original paths (do not copy into project unless necessary). Association: All / Implementation and Simulation. Select `hydracore_top` as implementation top. If the dialog cannot add across folders, repeat for each file. All are Verilog-2001.

- `rtl/cpu/rv32_core.v`
- `rtl/memory/hydra_program.v`
- `rtl/cache/hydra_msi.v`
- `rtl/soc/hydracore_soc.v`
- `rtl/peripherals/hydra_uart.v`
- `rtl/monitor/hydra_telemetry.v`
- `rtl/video/hydra_vga.v`
- `rtl/soc/hydracore_top.v`

Add `constraints/hydracore_top.ucf` as Implementation Only. No other UCF. Do not add reference `.mem`, `.S`, `.py` or testbenches to Implementation.

## 3. Add simulation sources
Project > Add Source, association Simulation only (Behavioral Simulation). If source association is not offered, inspect Sources properties and ensure TBs are excluded from implementation.

- `tb/unit/rv32_core_tb.v`
- `tb/unit/hydra_msi_tb.v`
- `tb/system/hydracore_soc_tb.v`
- `tb/unit/hydra_uart_tb.v`
- `tb/unit/hydra_vga_tb.v`
- `tb/unit/hydra_telemetry_tb.v`

In the Design panel choose Simulation > Behavioral. Select `rv32_core_tb`, right-click Set as Top Module if necessary; expand ISim Simulator and double-click Simulate Behavioral Model. In ISim console run `run all` (or toolbar Run All). Expected `RV32 CORE: PASS`. If the simulator stops at the default 1 us, use Run All. A testbench `$finish` is normal only if PASS printed with no FAIL. Capture console and waveform; send output if errors. Do not use `$finish` alone as PASS.

Order and expected terminal banners:
1. rv32_core_tb — RV32 CORE: PASS
2. hydra_msi_tb — HYDRA MSI: PASS (directed + 256 seeded requests + readback)
3. hydracore_soc_tb — HYDRACORE SOC: PASS (also two MODE lines)
4. hydra_uart_tb — HYDRA UART: PASS
5. hydra_vga_tb — HYDRA VGA: PASS
6. hydra_telemetry_tb — HYDRA TELEMETRY: PASS

The VGA and telemetry simulations run tens of milliseconds of simulated time. Disable unnecessary waveform logging to avoid USB/storage growth. Do not infer lab wall-clock time from simulation time.

## 4. Implementation only after RTL gates
Switch to Implementation, set `hydracore_top` as top. Run Synthesize-XST; inspect warnings, latches, inferred RAM, utilization and report. Run Translate, Map, Place & Route. Check actual part, all physical LOCs, all clocks, unconstrained paths, timing summary and setup/hold at 20 ns. Inspect I/O bank electrical settings against existing working constraints. Use XST Speed/Normal, MAP area packing, PAR High effort, cost table entry 1 to match the reported build. VGA DAC output timing requires external DAC validation; internal 50 MHz timing alone cannot prove external sampling margins. Do not program if unexplained pin/timing errors. Generate Programming File only after review, then iMPACT JTAG using same known lab board flow. Save `.bit`, `.syr`, `.mrp`, `.par`, `.twr` and screenshots outside the tracked source tree. Do not overwrite earlier project bitstreams.

## 5. Optional physical dashboard
South button resets and samples SW0 (0=false sharing, 1=padded). East button toggles mode and resets benchmark, with debounce. UART commands ASCII 0/1 restart respective mode. The hardware executes the same firmware instruction count in both modes. Verify J9 cable and DAC wiring used in earlier projects. Use `/dev/ttyS0` only if detected and permitted; no chmod/sudo. Start local dashboard after physical bring-up: `python3 dashboard/host/dashboard.py --port /dev/ttyS0 --csv hydra_telemetry.csv`, open http://127.0.0.1:8765. Stop with Ctrl-C. Inspect CSV and confirm results before public demo.

## 6. Validate both modes
Compare the browser counters and ten VGA rows to the [validation table](VALIDATION.md). Click RUN FALSE SHARING then FIX FALSE SHARING / RESTART; verify both modes, results and no faults. Program only the XC3S500E FPGA using Boundary Scan, leave flash and other devices in bypass. The pinout targets the university lab external RGB888 DAC, not a generic onboard three-bit VGA connection. Confirm wiring before programming.
