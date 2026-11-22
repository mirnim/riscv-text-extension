.option arch, +zicsr
.section .text.init
.globl _start
_start:
    la   sp, _stack_top
    la   t0, insn_trap      # the *_insn variants' custom instructions trap here
    csrw mtvec, t0
    la   t0, insn_regs
    csrw mscratch, t0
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

/* Emulates the riscv_cpu core's custom-0 instructions (opcode 0x0B, funct7 0;
 * funct3 0-3 = TCOR, TCORL, PACK6, UTF8SEQ, as in its alu.sv), which QEMU
 * rejects as illegal.  tools/cycles.py skips every instruction between
 * __insn_emu_start and __insn_emu_end, so an emulated instruction costs one
 * cycle, as on the core.  Any other trap ends the run as a failure (code 0x7F).
 * mscratch holds insn_regs, where x0-x31 are saved by number. */
.section .text.insn_emu, "ax"
.balign 4
.globl __insn_emu_start, __insn_emu_end
__insn_emu_start:
insn_trap:
    csrrw sp, mscratch, sp  # sp = insn_regs, mscratch = the trapped code's sp
    sw   zero, 0(sp)
    sw   x1, 4(sp)
    sw   x3, 12(sp)
    sw   x4, 16(sp)
    sw   x5, 20(sp)
    sw   x6, 24(sp)
    sw   x7, 28(sp)
    sw   x8, 32(sp)
    sw   x9, 36(sp)
    sw   x10, 40(sp)
    sw   x11, 44(sp)
    sw   x12, 48(sp)
    sw   x13, 52(sp)
    sw   x14, 56(sp)
    sw   x15, 60(sp)
    sw   x16, 64(sp)
    sw   x17, 68(sp)
    sw   x18, 72(sp)
    sw   x19, 76(sp)
    sw   x20, 80(sp)
    sw   x21, 84(sp)
    sw   x22, 88(sp)
    sw   x23, 92(sp)
    sw   x24, 96(sp)
    sw   x25, 100(sp)
    sw   x26, 104(sp)
    sw   x27, 108(sp)
    sw   x28, 112(sp)
    sw   x29, 116(sp)
    sw   x30, 120(sp)
    sw   x31, 124(sp)
    csrr t0, mscratch
    sw   t0, 8(sp)
    csrr t0, mcause
    li   t1, 2              # illegal instruction
    bne  t0, t1, insn_fail
    csrr t0, mepc
    lw   t1, 0(t0)          # the instruction
    andi t2, t1, 0x7F
    li   t3, 0x0B
    bne  t2, t3, insn_fail
    srli t2, t1, 25         # funct7
    bnez t2, insn_fail
    srli t2, t1, 13         # rs1 * 4
    andi t2, t2, 0x7C
    add  t2, sp, t2
    lw   a0, 0(t2)
    srli t2, t1, 18         # rs2 * 4
    andi t2, t2, 0x7C
    add  t2, sp, t2
    lw   a1, 0(t2)
    srli t2, t1, 12         # funct3
    andi t2, t2, 7
    beqz t2, 1f             # 0: TCOR  (t2 = 0)
    li   t3, 1
    beq  t2, t3, 1f         # 1: TCORL (t2 = 1)
    li   t3, 2
    beq  t2, t3, 2f         # 2: PACK6
    li   t3, 3
    beq  t2, t3, 3f         # 3: UTF8SEQ
    j    insn_fail

1:  # TCOR: bit i = lane i of rs1 is in the range rs2[7:0] (lo) .. rs2[15:8] (hi),
    # which wraps past 0xFF when lo > hi, or equals rs2[23:16] or rs2[31:24]
    # (t2 = 1 for TCORL: 0xFF in lane i instead)
    andi a3, a1, 0xFF       # lo
    srli a4, a1, 8
    andi a4, a4, 0xFF       # hi
    srli a5, a1, 16
    andi a5, a5, 0xFF       # c0
    srli a6, a1, 24         # c1
    sltu t6, a4, a3         # wrap = hi < lo
    li   a2, 0
    li   t3, 1              # result bit of the current lane
    li   t4, 16
5:  andi t5, a0, 0xFF
    beq  t5, a5, 6f
    beq  t5, a6, 6f
    bnez t6, 4f
    bltu t5, a3, 7f         # lo <= b <= hi
    bltu a4, t5, 7f
    j    6f
4:  bgeu t5, a3, 6f         # wrap: b >= lo or b <= hi
    bgeu a4, t5, 6f
    j    7f
6:  or   a2, a2, t3
7:  srli a0, a0, 8
    slli t3, t3, 1
    bne  t3, t4, 5b
    beqz t2, insn_done      # TCOR
    li   t3, 0              # TCORL: bit i -> 0xFF in lane i
    li   t4, 0xFF
    li   a0, 0
5:  andi t5, a2, 1
    beqz t5, 6f
    sll  t5, t4, t3
    or   a0, a0, t5
6:  srli a2, a2, 1
    addi t3, t3, 8
    bnez a2, 5b
    mv   a2, a0
    j    insn_done

2:  # PACK6: the 6-bit groups in lanes 0-3 of rs1 (bits [5:0], lane 0 first)
    # as a 24-bit string, its 3 bytes in lanes 0-2 (memory order)
    li   a3, 0
    li   t3, 0
    li   t4, 4
5:  andi t5, a0, 0x3F
    slli a3, a3, 6
    or   a3, a3, t5         # a3 = g0 g1 g2 g3, big-endian
    srli a0, a0, 8
    addi t3, t3, 1
    bne  t3, t4, 5b
    srli a2, a3, 16         # lane 0 = bits 23:16
    srli t5, a3, 8
    andi t5, t5, 0xFF
    slli t5, t5, 8
    or   a2, a2, t5
    andi t5, a3, 0xFF
    slli t5, t5, 16
    or   a2, a2, t5
    j    insn_done

3:  # UTF8SEQ: a0 = cur, a1 = prev; bit i = byte i of cur breaks a UTF-8
    # multi-byte sequence given the 3 bytes before it (the top of prev):
    # it is a continuation byte (10xxxxxx) exactly when a byte 1 back is 11xxxxxx,
    # 2 back 111xxxxx or 3 back 1111xxxx; and the byte after E0 / ED / F0 / F4
    # is in A0-BF / 80-9F / 90-BF / 80-8F.  Single bytes that are never valid
    # (C0, C1, F5-FF) are not checked: software uses TCOR for those.
    # b[0..6] = prev bytes 1-3, cur bytes 0-3, at insn_scratch.
    la   t3, insn_scratch
    srli t4, a1, 8
    sb   t4, 0(t3)
    srli t4, a1, 16
    sb   t4, 1(t3)
    srli t4, a1, 24
    sb   t4, 2(t3)
    sb   a0, 3(t3)
    srli t4, a0, 8
    sb   t4, 4(t3)
    srli t4, a0, 16
    sb   t4, 5(t3)
    srli t4, a0, 24
    sb   t4, 6(t3)
    li   a2, 0
    li   t4, 3
.Lu8_lane:
    add  t5, t3, t4
    lbu  a3, 0(t5)          # b[k]
    lbu  a4, -1(t5)         # b[k-1]
    lbu  a5, -2(t5)         # b[k-2]
    lbu  a6, -3(t5)         # b[k-3]
    sltiu a5, a5, 0xE0
    xori a5, a5, 1          # b[k-2] >= E0
    sltiu a6, a6, 0xF0
    xori a6, a6, 1          # b[k-3] >= F0
    sltiu a7, a4, 0xC0
    xori a7, a7, 1          # b[k-1] >= C0
    or   a7, a7, a5
    or   a7, a7, a6         # expect a continuation byte
    andi a5, a3, 0xC0
    addi a5, a5, -0x80
    seqz a5, a5             # is a continuation byte
    xor  a7, a7, a5         # r = expect != cont
    andi a5, a3, 0xE0       # top 3 bits of b[k]
    andi a6, a3, 0xF0       # top 4 bits of b[k]
    li   t6, 0xE0
    bne  a4, t6, 1f
    addi a5, a5, -0xA0      # after E0: needs 101xxxxx
    snez a5, a5
    or   a7, a7, a5
1:  li   t6, 0xED
    bne  a4, t6, 1f
    addi a5, a5, -0x80      # after ED: needs 100xxxxx
    snez a5, a5
    or   a7, a7, a5
1:  li   t6, 0xF0
    bne  a4, t6, 1f
    addi t6, a6, -0x80      # after F0: not 1000xxxx
    seqz t6, t6
    or   a7, a7, t6
1:  li   t6, 0xF4
    bne  a4, t6, 1f
    addi t6, a6, -0x80      # after F4: needs 1000xxxx
    snez t6, t6
    or   a7, a7, t6
1:  addi t6, t4, -3
    sll  a7, a7, t6
    or   a2, a2, a7
    addi t4, t4, 1
    li   t6, 7
    bne  t4, t6, .Lu8_lane

insn_done:
    srli t2, t1, 5          # rd * 4
    andi t2, t2, 0x7C
    beqz t2, 8f
    add  t2, sp, t2
    sw   a2, 0(t2)
8:  csrr t0, mepc
    addi t0, t0, 4
    csrw mepc, t0
    csrw mscratch, sp
    lw   x1, 4(sp)
    lw   x3, 12(sp)
    lw   x4, 16(sp)
    lw   x5, 20(sp)
    lw   x6, 24(sp)
    lw   x7, 28(sp)
    lw   x8, 32(sp)
    lw   x9, 36(sp)
    lw   x10, 40(sp)
    lw   x11, 44(sp)
    lw   x12, 48(sp)
    lw   x13, 52(sp)
    lw   x14, 56(sp)
    lw   x15, 60(sp)
    lw   x16, 64(sp)
    lw   x17, 68(sp)
    lw   x18, 72(sp)
    lw   x19, 76(sp)
    lw   x20, 80(sp)
    lw   x21, 84(sp)
    lw   x22, 88(sp)
    lw   x23, 92(sp)
    lw   x24, 96(sp)
    lw   x25, 100(sp)
    lw   x26, 104(sp)
    lw   x27, 108(sp)
    lw   x28, 112(sp)
    lw   x29, 116(sp)
    lw   x30, 120(sp)
    lw   x31, 124(sp)
    lw   sp, 8(sp)
    mret

insn_fail:
    li   t0, 0x100000
    li   t1, 0x7F3333       # fail code 0x7F
    sw   t1, 0(t0)
9:  j    9b
__insn_emu_end:

.section .bss
.balign 4
insn_regs: .space 128
insn_scratch: .space 16
