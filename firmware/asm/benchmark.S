/* Program template: hydra_program.v specializes BASE to 0, 4 or 16.
 * EBREAK is a HydraCore platform halt, not a standard trap handler. */
#ifndef BASE
#define BASE 0
#endif
.section .text
.globl _start
_start:
 addi x1,x0,BASE
 addi x2,x0,128
loop:
 lw x3,0(x1)
 addi x3,x3,1
 sw x3,0(x1)
 addi x2,x2,-1
 bne x2,x0,loop
 ebreak
