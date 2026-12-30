# UART / VGA interface
UART 115200 8N1, J9 DCE interface, 50 MHz / 434 cycles per bit. RX commands ASCII '0'/'1' trigger false-sharing/padded experiment reset. Commands are not acknowledged separately; verify mode in next snapshot. A reset may truncate a frame; host seeks sync and checks XOR. Frame length 56 bytes, sent after 20 ms idle plus transmission time (~4.9 ms). Little endian.
- bytes 0..1: A5 5A
- 2: protocol version 1
- 3: flags bit0 padded, bit1 initialized, bits3:2 halted core mask, bits5:4 fault core mask
- 4: line-0 MSI state, bits1:0 core0, bits3:2 core1
- 5: last event 1 hit, 2 miss, 3 dirty peer writeback/downgrade, 4 invalidation; 0 none
- 6..53: 12 uint32 LE: cycles, retired0, retired1, hits, misses, invalidations, writebacks, busy_cycles, result0, result1, pc0, pc1
- 54: XOR bytes 2..53 (not CRC; limited corruption detection)
- 55: 0D

VGA: 640x480 visible, 800x525 total, negative sync, nominal 25 MHz DAC clock. External DAC on TMU-specific pins. Top stripe amber=false sharing, green=padded. Core status boxes: blue running, green halted, red fault, grey initializing. Cache line zero: amber M, green S, slate I. Ten unlabeled hex rows from top: cycles, ret0, ret1, hits, misses, invalidations, writebacks, busy_cycles, result0, result1. Bottom bar green when both halted and no fault. The hexadecimal diagnostic display is the v0.1.3 design. All values come from RTL. A quick run may end before a displayed frame; future trace/throttle features are needed for stepwise visual presentation.
