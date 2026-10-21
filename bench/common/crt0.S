.section .text.init
.globl _start
_start:
    la   sp, _stack_top
    la   t0, __bss_start
    la   t1, __bss_end
1:  bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b
2:  call main
    li   t0, 0x100000
    beqz a0, 3f
    slli a0, a0, 16
    li   t1, 0x3333
    or   t1, t1, a0         # fail code
    sw   t1, 0(t0)
    j    4f                 # don't fall into the pass write: QEMU would take whichever lands last
3:  li   t1, 0x5555         # pass
    sw   t1, 0(t0)
4:  j    4b