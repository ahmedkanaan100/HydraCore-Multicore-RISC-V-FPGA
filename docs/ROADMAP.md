# Development history and scope

- v0.1: two compact multicycle cores, private logical caches, shared data memory, counters, UART/VGA. Behavioral baseline passed in the lab.
- v0.1.1: single-port synchronous shared RAM template; first synthesis fit attempt exceeded the device capacity.
- v0.1.2: centralized single-port distributed cache-data RAM reduced LUT cost and enabled physical implementation. Full UART capture of both benchmark modes.
- v0.1.3: fixed-width VGA coordinate arithmetic and explicit nibble selection, strengthened VGA testbench. Six lab simulation tests passed; post-route timing and physical VGA passed. Final padded-mode photo shows live UART and matching VGA values.

Possible future work: complete ISA testing, pipelining, local-hit paths, larger caches, loadable firmware, atomic/synchronization instructions, trace FIFO with per-event timestamps, coverage and formal verification. These are not features of this release.
