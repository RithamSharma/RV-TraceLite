.section .text.start
.globl _start
_start:
    li sp, 0x1000
    call workload
    li t0, 0x300
    sw a0, 0(t0)
    .word 0xffffffff
