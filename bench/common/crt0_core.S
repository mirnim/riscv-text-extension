/* Start-up for the riscv_cpu core, like ../start.s: run main, then spin.
 * main's return value (0 = pass) is stored in bench_result, so the
 * testbench or a waveform can check it.  1 is then stored at address 4096
 * (the testbench's mem[1024]), pass or fail, which makes it $finish.  sp is
 * left as the core resets it (as for ../start.s) unless CORE_STACK_TOP is
 * defined. */
.section .text.init
.globl _start
_start:
#ifdef CORE_STACK_TOP
    li   sp, CORE_STACK_TOP
#endif
    la   t0, __bss_start
    la   t1, __bss_end
1:  bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b
2:  call main
    la   t0, bench_result
    sw   a0, 0(t0)
    li   t0, 4096
    li   t1, 1
    sw   t1, 0(t0)
3:  j    3b

.section .bss
.balign 4
.globl bench_result
bench_result: .word 0
