# Architecture — v0.1.3 implementation
Two custom multicycle in-order execution engines, each with 32 integer registers, byte-addressed PC and blocking data interface. Harvard-style separate small instruction ROM instances, a single 4 KiB shared data address space. No cache for instruction fetch. Each core can run independently and can stall on its data access. Programs differ by base address, not instruction count. This implementation has no pipeline stages operating concurrently; that is explicitly a follow-on.

## Memory map
- Instruction PC: 0x00000000–0x0000001c (8 instructions, fixed ROM for each core). Other PCs deliver illegal instruction.
- Data: 0x00000000–0x00000fff, word-aligned bus requests, byte strobes for SB/SH. Little endian.
- Core 0 counter at 0x000, Core 1 counter at 0x004 in false-sharing mode or 0x010 in padded mode.
- Separate instruction/data spaces mean overlapping addresses are intentional.
- Reset: invalidate caches, clear 1024 words of shared RAM sequentially, hold CPUs reset until initialized. Dirty data are intentionally discarded on experiment reset. No persistence across runs.

## Coherence
Each cache has 8 direct-mapped lines, 4 words/line, 5-bit tag (address [11:7]), 3-bit index [6:4], 2-bit word offset [3:2], 2-bit MSI state. I=0 S=1 M=2. Per-core cache data logically independent but controller and port access centralized. All transactions serialized; round-robin arbitration when both request. CPU requests held until ready. Writes to S require peer invalidation. Miss evicts local M to RAM before snooping peer. Peer M writes back before any refill; peer transitions M→S for reads, M→I for writes. Shared copies invalidated on write ownership. New line refilled from RAM and then access applied. Dirty data may remain in caches at completion; memory read through coherent fabric observes latest value. No atomic operations or locks, no memory-mapped I/O, no interrupts. Blocking order is stronger than the weak memory behaviors allowed by RVWMO for supported aligned accesses; no full architectural compliance claim.

## Metrics
Cycles counted after initialization until both halt. Retired counts include platform EBREAK. Total hits/misses count individual CPU data accesses. Invalidations count valid peer lines invalidated. Writebacks count complete dirty lines requested for eviction or peer ownership transfer (counter increments at start). Busy cycles count all fabric non-idle cycles after init including response. Aggregate IPC=(ret0+ret1)/cycles. Busy percentage=busy_cycles/cycles, includes cache-hit service, not off-chip bus usage. See [validation](VALIDATION.md) for measured results.

## Resource strategy
4 KiB RAM vs report's proposed 16 KiB, 128 B/core vs proposed 1 KiB, no trace FIFO yet. FPGA raw BRAM 45 KiB includes parity overhead. The final build uses 2 RAMB16 primitives and 128 LUTs for distributed cache RAM; see implementation evidence. VGA uses direct geometry/hex rendering, not framebuffer. UART snapshot uses finite bandwidth and is not a cycle-by-cycle trace. Full event visualization is future work.
