/* Start-up for the riscv_cpu core, like ../start.s: run main, then spin.
 * main's return value (0 = pass) is stored in bench_result, so the
 * testbench or a waveform can check it.  1 is then stored at 0x7FFC, the last
 * word of the core's 32 KB memory (the testbench's mem[8191]), pass or fail,
 * which makes it $finish; the stack starts below it, so no code or data is
 * overwritten and the reset button can rerun the program.  sp is
 * set to CORE_STACK_TOP (build.sh passes 0x7FF0 by default): a program loaded
 * over UART keeps the previous program's register values, so it can't rely on
 * the core's reset state. */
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
    li   t0, 0x7FFC
    li   t1, 1
    sw   t1, 0(t0)
3:  j    3b

.section .bss
.balign 4
.globl bench_result
bench_result: .word 0
