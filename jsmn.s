	.file	"jsmn.c"
	.option nopic
	.attribute arch, "rv32i2p1_m2p0_b1p0_zmmul1p0_zba1p0_zbb1p0_zbs1p0"
	.attribute unaligned_access, 0
	.attribute stack_align, 16
	.text
	.align	2
	.globl	jsmn_parse
	.type	jsmn_parse, @function
jsmn_parse:
	lw	a7,0(a0)
	lw	t2,4(a0)
	bleu	a2,a7,.L89
	addi	sp,sp,-48
	sw	s0,44(sp)
	sw	s1,40(sp)
	sw	s2,36(sp)
	sw	s3,32(sp)
	sw	s4,28(sp)
	sw	s5,24(sp)
	sw	s6,20(sp)
	mv	s4,a4
	sw	s7,16(sp)
	sw	s8,12(sp)
	sw	s9,8(sp)
	sw	s10,4(sp)
	li	t3,58
	li	t1,44
	li	a4,93
	li	t0,23
	li	t5,94
	li	s6,8
	li	s2,-1
	li	s0,123
	li	s5,125
	li	s1,91
	li	t4,34
	li	t6,92
	li	s3,117
.L2:
	add	a5,a1,a7
	lbu	a5,0(a5)
	beq	a5,zero,.L3
	beq	a5,t3,.L4
	bgtu	a5,t3,.L5
	beq	a5,t4,.L6
	bgtu	a5,t4,.L7
	addi	a5,a5,-9
	andi	a6,a5,0xff
	bgtu	a6,t0,.L8
	li	a5,8388608
	addi	a5,a5,19
	bext	a5,a5,a6
	beq	a5,zero,.L8
.L101:
	addi	a7,a7,1
.L15:
	sw	a7,0(a0)
	bgtu	a2,a7,.L2
.L3:
	beq	a3,zero,.L1
	lw	a4,4(a0)
	addi	a5,a4,-1
	blt	a5,zero,.L1
	slli	a4,a4,4
	add	a3,a3,a4
	li	a4,-1
.L66:
	lw	a2,-12(a3)
	addi	a5,a5,-1
	beq	a2,a4,.L64
	lw	a2,-8(a3)
	beq	a2,a4,.L65
.L64:
	addi	a3,a3,-16
	bne	a5,a4,.L66
.L1:
	lw	s0,44(sp)
	lw	s1,40(sp)
	lw	s2,36(sp)
	lw	s3,32(sp)
	lw	s4,28(sp)
	lw	s5,24(sp)
	lw	s6,20(sp)
	lw	s7,16(sp)
	lw	s8,12(sp)
	lw	s9,8(sp)
	lw	s10,4(sp)
	mv	a0,t2
	addi	sp,sp,48
	jr	ra
.L8:
	mv	a6,a7
	bleu	a2,a7,.L51
.L50:
	add	a5,a1,a6
	lbu	a5,0(a5)
	addi	s8,a5,-32
	addi	s7,a5,-9
	andi	s8,s8,0xff
	andi	s7,s7,0xff
	andi	s9,a5,223
	beq	a5,zero,.L51
	beq	a5,t1,.L51
	bgtu	a5,t1,.L53
	li	a5,8388608
	addi	a5,a5,19
	bext	a5,a5,s7
	bgtu	s7,t0,.L54
	bne	a5,zero,.L51
.L54:
	addi	a6,a6,1
	bgtu	s8,t5,.L100
.L55:
	sw	a6,0(a0)
	bne	a2,a6,.L50
.L51:
	beq	a3,zero,.L106
	lw	a5,4(a0)
	bleu	s4,a5,.L103
	addi	s7,a5,1
	sw	s7,4(a0)
	slli	a5,a5,4
	lw	s7,8(a0)
	add	a5,a3,a5
	sw	zero,12(a5)
	sw	s6,0(a5)
	sw	a7,4(a5)
	sw	a6,8(a5)
	addi	t2,t2,1
	beq	s7,s2,.L60
	slli	s7,s7,4
	add	s7,a3,s7
	lw	a5,12(s7)
	addi	a5,a5,1
	sw	a5,12(s7)
.L60:
	mv	a7,a6
	j	.L15
.L53:
	beq	s9,a4,.L51
	beq	a5,t3,.L51
	addi	a6,a6,1
	bleu	s8,t5,.L55
.L100:
	sw	a7,0(a0)
.L24:
	li	t2,-2
	j	.L1
.L5:
	beq	a5,s0,.L11
	bgtu	a5,s0,.L12
	beq	a5,s1,.L11
	bne	a5,a4,.L8
	beq	a3,zero,.L101
	li	s9,2
.L21:
	lw	a6,4(a0)
	addi	a5,a6,-1
	blt	a5,zero,.L22
	slli	s7,a6,4
	addi	a6,a3,-16
	add	a6,a6,s7
	li	s7,-1
.L26:
	lw	s8,4(a6)
	beq	s8,s7,.L23
	lw	s8,8(a6)
	beq	s8,s7,.L107
.L23:
	addi	a5,a5,-1
	addi	a6,a6,-16
	bne	a5,s7,.L26
	li	t2,-2
	j	.L1
.L7:
	bne	a5,t1,.L8
	beq	a3,zero,.L101
	lw	a5,8(a0)
	beq	a5,s2,.L101
	slli	a5,a5,4
	add	a5,a3,a5
	lw	a5,0(a5)
	li	a6,1
	addi	a5,a5,-1
	bgtu	a5,a6,.L46
	add	a7,a7,a6
	j	.L15
.L11:
	addi	t2,t2,1
	beq	a3,zero,.L101
	lw	s8,4(a0)
	bleu	s4,s8,.L17
	addi	a6,s8,1
	sw	a6,4(a0)
	lw	s7,8(a0)
	slli	a6,s8,4
	add	a6,a3,a6
	sw	s2,8(a6)
	sw	zero,12(a6)
	beq	s7,s2,.L18
	slli	s7,s7,4
	add	s7,a3,s7
	lw	s9,12(s7)
	addi	s9,s9,1
	sw	s9,12(s7)
.L18:
	addi	a5,a5,-123
	snez	a5,a5
	addi	a5,a5,1
	sw	a7,4(a6)
	sw	a5,0(a6)
	sw	s8,8(a0)
	addi	a7,a7,1
	j	.L15
.L4:
	lw	a5,4(a0)
	addi	a7,a7,1
	addi	a5,a5,-1
	sw	a5,8(a0)
	j	.L15
.L6:
	addi	s7,a7,1
	sw	s7,0(a0)
	mv	a6,s7
	bgtu	a2,s7,.L28
	j	.L29
.L34:
	addi	a6,a6,1
.L39:
	sw	a6,0(a0)
	bleu	a2,a6,.L29
.L28:
	add	a5,a1,a6
	lbu	a5,0(a5)
	beq	a5,zero,.L29
	beq	a5,t4,.L108
	bne	a5,t6,.L34
	addi	a5,a6,1
	bleu	a2,a5,.L29
	sw	a5,0(a0)
	add	a5,a1,a5
	lbu	a5,0(a5)
	bgtu	a5,s3,.L100
	bleu	a5,s1,.L109
	li	s8,21233664
	addi	s8,s8,1089
	addi	s9,a5,-92
	bext	s10,s8,s9
	bne	s10,zero,.L37
	bne	a5,s3,.L100
	addi	s8,a6,2
	sw	s8,0(a0)
	bleu	a2,s8,.L29
	add	a5,a1,s8
	lbu	a5,0(a5)
	beq	a5,zero,.L73
	andi	s8,a5,-33
	addi	s8,s8,-65
	addi	a5,a5,-48
	sltiu	s8,s8,6
	sltiu	a5,a5,10
	seqz	s8,s8
	seqz	a5,a5
	and	a5,s8,a5
	bne	a5,zero,.L100
	addi	s8,a6,3
	sw	s8,0(a0)
	bleu	a2,s8,.L29
	add	a5,a1,s8
	lbu	a5,0(a5)
	beq	a5,zero,.L73
	andi	s8,a5,-33
	addi	s8,s8,-65
	addi	a5,a5,-48
	sltiu	s8,s8,6
	sltiu	a5,a5,10
	seqz	s8,s8
	seqz	a5,a5
	and	a5,s8,a5
	bne	a5,zero,.L100
	addi	s8,a6,4
	sw	s8,0(a0)
	bleu	a2,s8,.L29
	add	a5,a1,s8
	lbu	a5,0(a5)
	beq	a5,zero,.L73
	andi	s8,a5,-33
	addi	s8,s8,-65
	addi	a5,a5,-48
	sltiu	s8,s8,6
	sltiu	a5,a5,10
	seqz	s8,s8
	seqz	a5,a5
	and	a5,s8,a5
	bne	a5,zero,.L100
	addi	s8,a6,5
	sw	s8,0(a0)
	bleu	a2,s8,.L29
	add	a5,a1,s8
	lbu	a5,0(a5)
	beq	a5,zero,.L73
	andi	s8,a5,-33
	addi	s8,s8,-65
	addi	a5,a5,-48
	sltiu	s8,s8,6
	sltiu	a5,a5,10
	seqz	s8,s8
	seqz	a5,a5
	and	a5,s8,a5
	bne	a5,zero,.L100
	addi	a6,a6,6
	j	.L39
.L29:
	sw	a7,0(a0)
.L65:
	li	t2,-3
	j	.L1
.L12:
	bne	a5,s5,.L8
	li	s9,1
	beq	a3,zero,.L101
	j	.L21
.L109:
	beq	a5,t4,.L37
	li	s8,47
	bne	a5,s8,.L100
.L37:
	addi	a6,a6,2
	j	.L39
.L103:
	sw	a7,0(a0)
.L17:
	li	t2,-1
	j	.L1
.L107:
	lw	s8,0(a6)
	bne	s8,s9,.L24
	sw	s7,8(a0)
	addi	a7,a7,1
	sw	a7,8(a6)
	slli	a6,a5,4
	add	a6,a3,a6
	li	s7,-1
	j	.L25
.L27:
	addi	a5,a5,-1
	addi	a6,a6,-16
	beq	a5,s7,.L15
.L25:
	lw	s8,4(a6)
	beq	s8,s7,.L27
	lw	s8,8(a6)
	bne	s8,s7,.L27
	sw	a5,8(a0)
	j	.L15
.L108:
	beq	a3,zero,.L110
	lw	a5,4(a0)
	bleu	s4,a5,.L103
	addi	s8,a5,1
	slli	a7,a5,4
	add	a7,a3,a7
	lw	a5,8(a0)
	sw	s8,4(a0)
	sw	s7,4(a7)
	li	s7,4
	sw	zero,12(a7)
	sw	a6,8(a7)
	sw	s7,0(a7)
	li	a7,-1
	addi	t2,t2,1
	beq	a5,a7,.L111
	slli	a5,a5,4
	add	a5,a3,a5
	lw	s7,12(a5)
	addi	a7,a6,1
	addi	a6,s7,1
	sw	a6,12(a5)
	j	.L15
.L106:
	addi	t2,t2,1
	mv	a7,a6
	j	.L15
.L46:
	lw	s7,4(a0)
	li	s8,-1
	li	s9,1
	slli	a6,s7,4
	add	s7,s7,s8
	add	a6,a3,a6
	bge	s7,zero,.L49
	j	.L112
.L48:
	addi	s7,s7,-1
	addi	a6,a6,-16
	beq	s7,s8,.L101
.L49:
	lw	a5,-16(a6)
	addi	a5,a5,-1
	bgtu	a5,s9,.L48
	lw	a5,-12(a6)
	beq	a5,s8,.L48
	lw	a5,-8(a6)
	bne	a5,s8,.L48
	sw	s7,8(a0)
	addi	a7,a7,1
	j	.L15
.L111:
	addi	a7,a6,1
	j	.L15
.L73:
	mv	a6,s8
	sw	s8,0(a0)
	j	.L28
.L110:
	addi	t2,t2,1
	addi	a7,a6,1
	j	.L15
.L22:
	li	a6,-1
	bne	a5,a6,.L101
	li	t2,-2
	j	.L1
.L112:
	add	a7,a7,s9
	j	.L15
.L89:
	beq	a3,zero,.L90
	lw	a4,4(a0)
	addi	a5,a4,-1
	blt	a5,zero,.L90
	slli	a4,a4,4
	add	a3,a3,a4
	li	a4,-1
.L93:
	lw	a2,-12(a3)
	addi	a5,a5,-1
	beq	a2,a4,.L95
	lw	a2,-8(a3)
	beq	a2,a4,.L96
.L95:
	addi	a3,a3,-16
	bne	a5,a4,.L93
.L90:
	mv	a0,t2
	ret
.L96:
	li	t2,-3
	j	.L90
	.size	jsmn_parse, .-jsmn_parse
	.align	2
	.globl	jsmn_init
	.type	jsmn_init, @function
jsmn_init:
	li	a5,-1
	sw	zero,0(a0)
	sw	zero,4(a0)
	sw	a5,8(a0)
	ret
	.size	jsmn_init, .-jsmn_init
	.section	.text.startup,"ax",@progbits
	.align	2
	.globl	main
	.type	main, @function
main:
	li	a0,0
	ret
	.size	main, .-main
	.ident	"GCC: (g6afcc4f6d) 16.1.0"
	.section	.note.GNU-stack,"",@progbits
