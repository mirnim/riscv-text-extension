	.file	"coreJSON.c"
	.option nopic
	.attribute arch, "rv32i2p1_b1p0_zba1p0_zbb1p0_zbs1p0"
	.attribute unaligned_access, 0
	.attribute stack_align, 16
	.text
	.section	.rodata.str1.4,"aMS",@progbits,1
	.align	2
.LC0:
	.string	"( buf != ((void *)0) ) && ( start != ((void *)0) ) && ( max > 0U ) && ( outValue != ((void *)0) )"
	.align	2
.LC1:
	.string	"coreJSON.c"
	.text
	.align	2
	.type	skipOneHexEscape, @function
skipOneHexEscape:
	seqz	a5,a2
	seqz	a4,a0
	or	a5,a5,a4
	bne	a5,zero,.L32
	lw	a5,0(a1)
	mv	a7,a0
	addi	a6,a5,6
	sgtu	a2,a2,a6
	sltu	a4,a5,a6
	and	a0,a4,a2
	beq	a0,zero,.L4
	add	a4,a7,a5
	lbu	t1,0(a4)
	li	a2,92
	beq	t1,a2,.L5
.L6:
	li	a0,0
	ret
.L5:
	lbu	a2,1(a4)
	li	a4,117
	bne	a2,a4,.L6
	addi	a2,a5,2
	bleu	a6,a2,.L25
	add	a2,a7,a2
	lbu	a4,0(a2)
	li	t1,5
	addi	a2,a4,-97
	andi	a2,a2,0xff
	bleu	a2,t1,.L8
	addi	a2,a4,-65
	andi	a2,a2,0xff
	bleu	a2,t1,.L9
	addi	a4,a4,-48
	andi	a4,a4,0xff
	li	a2,9
	bgtu	a4,a2,.L6
.L10:
	addi	a2,a5,3
	bleu	a6,a2,.L30
	add	a2,a7,a2
	lbu	a2,0(a2)
	li	t3,5
	addi	t1,a2,-97
	andi	t1,t1,0xff
	bleu	t1,t3,.L12
	addi	t1,a2,-65
	andi	t1,t1,0xff
	bleu	t1,t3,.L13
	addi	a2,a2,-48
	andi	t1,a2,0xff
	li	a2,9
	bgtu	t1,a2,.L6
.L14:
	slli	a4,a4,4
	addi	a2,a5,4
	or	a4,a4,t1
	bleu	a6,a2,.L30
	add	a2,a7,a2
	lbu	a2,0(a2)
	li	t3,5
	addi	t1,a2,-97
	andi	t1,t1,0xff
	bleu	t1,t3,.L16
	addi	t1,a2,-65
	andi	t1,t1,0xff
	bleu	t1,t3,.L17
	addi	a2,a2,-48
	andi	t1,a2,0xff
	li	a2,9
	bgtu	t1,a2,.L6
.L18:
	slli	a4,a4,4
	addi	a2,a5,5
	or	a4,a4,t1
	bleu	a6,a2,.L30
	add	a5,a7,a2
	lbu	a5,0(a5)
	li	a7,5
	addi	a2,a5,-97
	andi	a2,a2,0xff
	bgtu	a2,a7,.L20
	addi	a5,a5,-87
	andi	a5,a5,0xff
.L21:
	slli	a4,a4,4
	or	a5,a4,a5
.L23:
	sh	a5,0(a3)
	sw	a6,0(a1)
.L4:
	ret
.L25:
	li	a5,0
	beq	a2,a6,.L23
	j	.L6
.L8:
	addi	a4,a4,-87
	andi	a4,a4,0xff
	j	.L10
.L30:
	mv	a5,a4
	beq	a2,a6,.L23
	j	.L6
.L12:
	addi	a2,a2,-87
	andi	t1,a2,0xff
	j	.L14
.L16:
	addi	a2,a2,-87
	andi	t1,a2,0xff
	j	.L18
.L9:
	addi	a4,a4,-55
	andi	a4,a4,0xff
	j	.L10
.L20:
	addi	a2,a5,-65
	andi	a2,a2,0xff
	bgtu	a2,a7,.L22
	addi	a5,a5,-55
	andi	a5,a5,0xff
	j	.L21
.L13:
	addi	a2,a2,-55
	andi	t1,a2,0xff
	j	.L14
.L17:
	addi	a2,a2,-55
	andi	t1,a2,0xff
	j	.L18
.L22:
	addi	a5,a5,-48
	andi	a5,a5,0xff
	li	a2,9
	bleu	a5,a2,.L21
	j	.L6
.L32:
	lui	a2,%hi(.LANCHOR0)
	lui	a3,%hi(.LC0)
	lui	a0,%hi(.LC1)
	addi	sp,sp,-16
	addi	a2,a2,%lo(.LANCHOR0)
	addi	a3,a3,%lo(.LC0)
	addi	a0,a0,%lo(.LC1)
	li	a1,692
	sw	ra,12(sp)
	call	__assert_func
	.size	skipOneHexEscape, .-skipOneHexEscape
	.section	.rodata.str1.4
	.align	2
.LC2:
	.string	"( buf != ((void *)0) ) && ( start != ((void *)0) ) && ( max > 0U )"
	.align	2
.LC3:
	.string	"( length >= 2U ) && ( length <= 4U )"
	.text
	.align	2
	.type	skipString, @function
skipString:
	addi	sp,sp,-64
	seqz	a7,a0
	seqz	a5,a2
	sw	ra,60(sp)
	or	a7,a7,a5
	bne	a7,zero,.L71
	lw	a5,0(a1)
	mv	t4,a1
	bgeu	a5,a2,.L37
	add	a4,a0,a5
	lbu	t1,0(a4)
	li	a4,34
	mv	a6,a0
	beq	t1,a4,.L72
.L37:
	lw	ra,60(sp)
	mv	a0,a7
	addi	sp,sp,64
	jr	ra
.L72:
	addi	a5,a5,1
	bgeu	a5,a2,.L37
	li	t3,92
	li	t5,31
	addi	t6,a2,-1
.L55:
	add	a3,a6,a5
	lbu	a4,0(a3)
	beq	a4,t1,.L73
	beq	a4,t3,.L74
	bleu	a4,t5,.L37
	sext.b	a3,a4
	blt	a3,zero,.L47
	addi	a5,a5,1
	bgtu	a2,a5,.L55
	j	.L37
.L74:
	bleu	t6,a5,.L37
	lbu	a4,1(a3)
	li	a1,117
	bgtu	a4,a1,.L37
	li	a3,91
	bleu	a4,a3,.L75
	li	a3,21233664
	addi	a3,a3,1089
	addi	a0,a4,-92
	bext	t2,a3,a0
	bne	t2,zero,.L40
	bne	a4,a1,.L37
	addi	a3,sp,42
	addi	a1,sp,44
	mv	a0,a6
	sw	a7,8(sp)
	sw	a5,44(sp)
	sw	a2,16(sp)
	sw	a6,12(sp)
	sh	zero,42(sp)
	sw	t1,20(sp)
	sw	t6,24(sp)
	sw	t4,28(sp)
	call	skipOneHexEscape
	lw	a7,8(sp)
	beq	a0,zero,.L37
	lhu	a3,42(sp)
	li	a5,1280
	li	a4,1023
	sh3add	a5,a5,a3
	zext.h	a5,a5
	lw	a6,12(sp)
	lw	a2,16(sp)
	lw	t1,20(sp)
	lw	t6,24(sp)
	lw	t4,28(sp)
	li	t3,92
	li	t5,31
	bleu	a5,a4,.L76
	li	a5,1152
	sh3add	a5,a5,a3
	zext.h	a5,a5
	bleu	a5,a4,.L37
	lw	a5,44(sp)
.L79:
	bgtu	a2,a5,.L55
	j	.L37
.L47:
	addi	a3,a4,62
	andi	a3,a3,0xff
	li	a1,50
	bgtu	a3,a1,.L37
	sw	s0,56(sp)
	sw	s1,52(sp)
	mv	a3,a4
	li	s0,0
.L48:
	slli	a3,a3,1
	sext.b	a1,a3
	mv	t0,s0
	addi	s0,s0,1
	blt	a1,zero,.L48
	beq	t0,zero,.L49
	li	a1,7
	sub	a1,a1,s0
	li	a3,-1
	sll	a3,a3,a1
	andn	a3,a4,a3
	add	t2,a5,t0
	li	a0,128
	j	.L50
.L78:
	add	a4,a6,a5
	lbu	a4,0(a4)
	andi	a1,a4,192
	bne	a1,a0,.L70
	slli	a3,a3,6
	andi	a4,a4,63
	or	a3,a4,a3
	beq	a5,t2,.L77
.L50:
	mv	s1,a5
	addi	a5,a5,1
	bgtu	a2,a5,.L78
.L70:
	lw	s0,56(sp)
	lw	s1,52(sp)
	j	.L37
.L75:
	beq	a4,t1,.L40
	li	a3,47
	bne	a4,a3,.L37
.L40:
	addi	a5,a5,2
	bgtu	a2,a5,.L55
	j	.L37
.L73:
	addi	a5,a5,1
	sw	a5,0(t4)
	li	a7,1
	j	.L37
.L77:
	addi	a5,t0,-1
	li	a4,2
	bgtu	a5,a4,.L49
	beq	s0,a4,.L52
	li	a5,3
	beq	s0,a5,.L53
	li	a5,-65536
	add	a5,a3,a5
	li	a4,1048576
	bgeu	a5,a4,.L70
.L54:
	addi	a5,s1,2
	lw	s0,56(sp)
	lw	s1,52(sp)
	bgtu	a2,a5,.L55
	j	.L37
.L52:
	addi	a3,a3,-128
	li	a5,1919
	bleu	a3,a5,.L54
	j	.L70
.L53:
	li	a5,61440
	addi	a5,a5,2047
	addi	a4,a3,-2048
	bgtu	a4,a5,.L70
	li	a5,-53248
	addi	a5,a5,-2048
	add	a3,a3,a5
	li	a5,2047
	bleu	a3,a5,.L70
	j	.L54
.L76:
	addi	a3,sp,42
	addi	a1,sp,44
	mv	a0,a6
	sw	a7,16(sp)
	sw	a2,12(sp)
	sw	a6,8(sp)
	call	skipOneHexEscape
	lw	a7,16(sp)
	beq	a0,zero,.L37
	lhu	a3,42(sp)
	li	a5,1152
	li	a4,1023
	sh3add	a5,a5,a3
	zext.h	a5,a5
	lw	a6,8(sp)
	lw	a2,12(sp)
	lw	t1,20(sp)
	lw	t6,24(sp)
	lw	t4,28(sp)
	li	t3,92
	li	t5,31
	bgtu	a5,a4,.L37
	lw	a5,44(sp)
	j	.L79
.L71:
	lui	a2,%hi(.LANCHOR0+20)
	lui	a3,%hi(.LC2)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+20)
	addi	a3,a3,%lo(.LC2)
	addi	a0,a0,%lo(.LC1)
	li	a1,857
	sw	s0,56(sp)
	sw	s1,52(sp)
	call	__assert_func
.L49:
	lui	a2,%hi(.LANCHOR0+32)
	lui	a3,%hi(.LC3)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+32)
	addi	a3,a3,%lo(.LC3)
	addi	a0,a0,%lo(.LC1)
	li	a1,495
	call	__assert_func
	.size	skipString, .-skipString
	.section	.rodata.str1.4
	.align	2
.LC4:
	.string	"( a != ((void *)0) ) && ( b != ((void *)0) )"
	.text
	.align	2
	.type	strnEq.part.0, @function
strnEq.part.0:
	lui	a3,%hi(.LC4)
	lui	a2,%hi(__func__.17)
	lui	a0,%hi(.LC1)
	addi	sp,sp,-16
	addi	a3,a3,%lo(.LC4)
	addi	a2,a2,%lo(__func__.17)
	addi	a0,a0,%lo(.LC1)
	li	a1,921
	sw	ra,12(sp)
	call	__assert_func
	.size	strnEq.part.0, .-strnEq.part.0
	.align	2
	.type	skipSpace.part.0, @function
skipSpace.part.0:
	lui	a2,%hi(.LANCHOR0+48)
	lui	a3,%hi(.LC2)
	lui	a0,%hi(.LC1)
	addi	sp,sp,-16
	addi	a2,a2,%lo(.LANCHOR0+48)
	addi	a3,a3,%lo(.LC2)
	addi	a0,a0,%lo(.LC1)
	li	a1,437
	sw	ra,12(sp)
	call	__assert_func
	.size	skipSpace.part.0, .-skipSpace.part.0
	.align	2
	.type	skipSpaceAndComma, @function
skipSpaceAndComma:
	seqz	a5,a1
	seqz	a4,a2
	mv	a6,a0
	or	a5,a5,a4
	seqz	a0,a0
	or	a0,a0,a5
	bne	a0,zero,.L101
	lw	a4,0(a1)
	bleu	a2,a4,.L94
	li	t1,-8388608
	addi	t1,t1,-20
	li	a7,23
.L88:
	add	a3,a6,a4
	lbu	a5,0(a3)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bleu	a5,a7,.L102
.L87:
	sw	a4,0(a1)
	bleu	a2,a4,.L94
	lbu	a3,0(a3)
	li	a5,44
	beq	a3,a5,.L103
.L94:
	ret
.L102:
	bext	a5,t1,a5
	bne	a5,zero,.L87
	addi	a4,a4,1
	bne	a2,a4,.L88
	sw	a2,0(a1)
	ret
.L103:
	addi	a4,a4,1
	bgeu	a4,a2,.L94
	li	t1,-8388608
	addi	t1,t1,-20
	li	a7,23
.L93:
	add	a3,a6,a4
	lbu	a5,0(a3)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bgtu	a5,a7,.L92
	bext	a5,t1,a5
	bne	a5,zero,.L92
	addi	a4,a4,1
	bgtu	a2,a4,.L93
	ret
.L92:
	bleu	a2,a4,.L94
	lbu	a5,0(a3)
	li	a3,93
	andi	a5,a5,223
	beq	a5,a3,.L94
	sw	a4,0(a1)
	li	a0,1
	ret
.L101:
	lui	a2,%hi(.LANCHOR0+60)
	lui	a3,%hi(.LC2)
	lui	a0,%hi(.LC1)
	addi	sp,sp,-16
	addi	a2,a2,%lo(.LANCHOR0+60)
	addi	a3,a3,%lo(.LC2)
	addi	a0,a0,%lo(.LC1)
	li	a1,1248
	sw	ra,12(sp)
	call	__assert_func
	.size	skipSpaceAndComma, .-skipSpaceAndComma
	.align	2
	.type	skipAnyScalar, @function
skipAnyScalar:
	addi	sp,sp,-32
	sw	s0,24(sp)
	sw	s1,20(sp)
	sw	a2,12(sp)
	sw	ra,28(sp)
	mv	s0,a0
	mv	s1,a1
	call	skipString
	lw	a2,12(sp)
	beq	a0,zero,.L150
.L139:
	lw	ra,28(sp)
	lw	s0,24(sp)
	lw	s1,20(sp)
	addi	sp,sp,32
	jr	ra
.L150:
	seqz	a0,s0
	seqz	a5,a2
	or	a0,a0,a5
	bne	a0,zero,.L151
	lw	a4,0(s1)
	bleu	a2,a4,.L139
	sub	a3,a2,a4
	li	a1,3
	add	a5,s0,a4
	bgtu	a3,a1,.L152
.L108:
	lbu	a5,0(a5)
	li	a3,45
	beq	a5,a3,.L153
.L133:
	li	a3,48
	bne	a5,a3,.L117
.L116:
	addi	a1,a4,1
.L118:
	bleu	a2,a1,.L126
	add	a5,s0,a1
	lbu	a5,0(a5)
	li	a4,46
	beq	a5,a4,.L154
.L123:
	andi	a5,a5,223
	li	a4,69
	bne	a5,a4,.L126
	addi	a4,a1,1
	bleu	a2,a4,.L126
	add	a5,s0,a4
	lbu	a3,0(a5)
	addi	a3,a3,-43
	andi	a3,a3,253
	beq	a3,zero,.L155
	mv	a0,a4
.L129:
	li	a3,9
	j	.L131
.L156:
	addi	a4,a4,1
	beq	a2,a4,.L130
	add	a5,s0,a4
.L131:
	lbu	a5,0(a5)
	addi	a5,a5,-48
	andi	a5,a5,0xff
	bleu	a5,a3,.L156
.L130:
	bgeu	a0,a4,.L126
.L146:
	mv	a1,a4
.L126:
	sw	a1,0(s1)
.L114:
	li	a0,1
.L158:
	lw	ra,28(sp)
	lw	s0,24(sp)
	lw	s1,20(sp)
	addi	sp,sp,32
	jr	ra
.L152:
	lbu	a1,0(a5)
	li	a6,116
	bne	a1,a6,.L157
	lbu	a1,1(a5)
	li	a3,114
	bne	a1,a3,.L111
	lbu	a1,2(a5)
	li	a3,117
	bne	a1,a3,.L111
	lbu	a1,3(a5)
	li	a3,101
	bne	a1,a3,.L111
.L147:
	addi	a4,a4,4
	sw	a4,0(s1)
	li	a0,1
	j	.L158
.L153:
	addi	a4,a4,1
	bleu	a2,a4,.L139
	add	a5,s0,a4
	lbu	a3,0(a5)
	li	a5,48
	beq	a3,a5,.L116
.L117:
	mv	a1,a4
	li	a3,9
	j	.L120
.L160:
	addi	a1,a1,1
	beq	a2,a1,.L159
.L120:
	add	a5,s0,a1
	lbu	a5,0(a5)
	addi	a5,a5,-48
	andi	a5,a5,0xff
	bleu	a5,a3,.L160
	bltu	a4,a1,.L118
	j	.L139
.L111:
	lbu	a1,0(a5)
	li	a3,110
	bne	a1,a3,.L108
	lbu	a1,1(a5)
	li	a3,117
	bne	a1,a3,.L113
	lbu	a3,2(a5)
	li	a1,108
	bne	a3,a1,.L113
	lbu	a1,3(a5)
	beq	a1,a3,.L147
.L113:
	lbu	a5,0(a5)
	j	.L133
.L159:
	bleu	a1,a4,.L139
	sw	a1,0(s1)
	j	.L114
.L155:
	addi	a4,a1,2
	mv	a0,a4
	add	a5,s0,a4
	bgtu	a2,a4,.L129
	sw	a1,0(s1)
	j	.L114
.L154:
	addi	a6,a1,1
	bleu	a2,a6,.L126
	mv	a4,a6
	li	a0,9
	j	.L125
.L161:
	addi	a4,a4,1
	bleu	a2,a4,.L146
.L125:
	add	a5,s0,a4
	lbu	a5,0(a5)
	addi	a3,a5,-48
	andi	a3,a3,0xff
	bleu	a3,a0,.L161
	bgeu	a6,a4,.L126
	mv	a1,a4
	bgtu	a2,a4,.L123
	sw	a1,0(s1)
	j	.L114
.L157:
	li	a6,4
	beq	a3,a6,.L111
	li	a3,102
	bne	a1,a3,.L111
	lbu	a1,1(a5)
	li	a3,97
	bne	a1,a3,.L111
	lbu	a1,2(a5)
	li	a3,108
	bne	a1,a3,.L111
	lbu	a1,3(a5)
	li	a3,115
	bne	a1,a3,.L111
	lbu	a1,4(a5)
	li	a3,101
	bne	a1,a3,.L111
	addi	a4,a4,5
	sw	a4,0(s1)
	li	a0,1
	j	.L158
.L151:
	lui	a2,%hi(.LANCHOR0+80)
	lui	a3,%hi(.LC2)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+80)
	addi	a3,a3,%lo(.LC2)
	addi	a0,a0,%lo(.LC1)
	li	a1,954
	call	__assert_func
	.size	skipAnyScalar, .-skipAnyScalar
	.section	.rodata.str1.4
	.align	2
.LC5:
	.string	"modeIsOpenBracket != false"
	.text
	.align	2
	.type	skipScalars, @function
skipScalars:
	addi	sp,sp,-64
	sw	ra,60(sp)
	andi	a4,a3,223
	li	a5,91
	bne	a4,a5,.L209
	seqz	a5,a0
	seqz	a4,a2
	sw	s3,44(sp)
	sw	s4,40(sp)
	or	a5,a5,a4
	mv	s4,a0
	mv	s3,a2
	bne	a5,zero,.L210
	lw	a4,0(a1)
	sw	s1,52(sp)
	mv	s1,a1
	bleu	a2,a4,.L165
	li	a0,-8388608
	addi	a0,a0,-20
	li	a1,23
.L167:
	add	a2,s4,a4
	lbu	a5,0(a2)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bleu	a5,a1,.L211
.L166:
	sw	a4,0(s1)
	bleu	s3,a4,.L165
	sw	s2,48(sp)
	li	s2,91
	lbu	a5,0(a2)
	beq	a3,s2,.L212
	li	a3,125
	bne	a5,a3,.L213
.L207:
	lw	s2,48(sp)
.L165:
	li	a0,1
.L203:
	lw	ra,60(sp)
	lw	s1,52(sp)
	lw	s3,44(sp)
	lw	s4,40(sp)
	addi	sp,sp,64
	jr	ra
.L211:
	bext	a5,a0,a5
	bne	a5,zero,.L166
	addi	a4,a4,1
	bne	s3,a4,.L167
	sw	s3,0(s1)
	j	.L165
.L213:
	sw	s6,32(sp)
	li	s6,-8388608
	sw	s0,56(sp)
	sw	s5,36(sp)
	sw	s7,28(sp)
	sw	a4,12(sp)
	addi	s6,s6,-20
	addi	s0,sp,12
	li	s5,23
.L192:
	mv	a2,s3
	mv	a1,s0
	mv	a0,s4
	call	skipString
	beq	a0,zero,.L208
	lw	a5,12(sp)
	bleu	s3,a5,.L179
.L181:
	add	a3,s4,a5
	lbu	a4,0(a3)
	addi	a4,a4,-9
	andi	a4,a4,0xff
	bgtu	a4,s5,.L180
	bext	a4,s6,a4
	bne	a4,zero,.L180
	addi	a5,a5,1
	bne	s3,a5,.L181
.L179:
	addi	a5,a5,1
	bleu	s3,a5,.L204
.L216:
	add	a3,s4,a5
	lbu	a4,0(a3)
	addi	a4,a4,-9
	andi	a4,a4,0xff
	bleu	a4,s5,.L214
.L185:
	sw	a5,12(sp)
	bleu	s3,a5,.L188
	lbu	a4,0(a3)
	andi	a4,a4,223
	beq	a4,s2,.L215
.L188:
	mv	a2,s3
	mv	a1,s0
	mv	a0,s4
	call	skipAnyScalar
	mv	s7,a0
	beq	a0,zero,.L191
	mv	a2,s3
	mv	a1,s0
	mv	a0,s4
	call	skipSpaceAndComma
	lw	a5,12(sp)
	sw	a5,0(s1)
	beq	a0,zero,.L191
	bgtu	s3,a5,.L192
.L208:
	lw	s0,56(sp)
	lw	ra,60(sp)
	lw	s2,48(sp)
	lw	s5,36(sp)
	lw	s6,32(sp)
	lw	s7,28(sp)
	lw	s1,52(sp)
	lw	s3,44(sp)
	lw	s4,40(sp)
	addi	sp,sp,64
	jr	ra
.L180:
	bleu	s3,a5,.L179
	lbu	a4,0(a3)
	li	a3,58
	beq	a4,a3,.L179
	li	a0,0
	j	.L208
.L214:
	bext	a4,s6,a4
	bne	a4,zero,.L185
	addi	a5,a5,1
	bgtu	s3,a5,.L216
.L204:
	sw	a5,12(sp)
	j	.L188
.L212:
	li	a3,93
	beq	a5,a3,.L207
	sw	s0,56(sp)
	sw	a4,12(sp)
	addi	s0,sp,12
.L176:
	mv	a2,s3
	mv	a1,s0
	mv	a0,s4
	call	skipAnyScalar
	beq	a0,zero,.L217
	mv	a2,s3
	mv	a1,s0
	mv	a0,s4
	call	skipSpaceAndComma
	lw	a5,12(sp)
	beq	a0,zero,.L218
	bgtu	s3,a5,.L176
.L173:
	lw	s0,56(sp)
	lw	s2,48(sp)
	sw	a5,0(s1)
	j	.L203
.L191:
	mv	a0,s7
	j	.L208
.L218:
	bleu	s3,a5,.L173
	add	s4,s4,a5
	lbu	a0,0(s4)
	addi	a0,a0,-93
	seqz	a0,a0
	j	.L173
.L217:
	lw	a5,12(sp)
	li	a0,1
	j	.L173
.L215:
	sw	a5,0(s1)
	j	.L208
.L210:
	sw	s0,56(sp)
	sw	s1,52(sp)
	sw	s2,48(sp)
	sw	s5,36(sp)
	sw	s6,32(sp)
	sw	s7,28(sp)
	call	skipSpace.part.0
.L209:
	lui	a2,%hi(.LANCHOR0+92)
	lui	a3,%hi(.LC5)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+92)
	addi	a3,a3,%lo(.LC5)
	addi	a0,a0,%lo(.LC1)
	li	a1,1408
	sw	s0,56(sp)
	sw	s1,52(sp)
	sw	s2,48(sp)
	sw	s3,44(sp)
	sw	s4,40(sp)
	sw	s5,36(sp)
	sw	s6,32(sp)
	sw	s7,28(sp)
	call	__assert_func
	.size	skipScalars, .-skipScalars
	.align	2
	.type	skipCollection, @function
skipCollection:
	addi	sp,sp,-112
	seqz	a5,a0
	seqz	a4,a2
	sw	ra,108(sp)
	sw	s0,104(sp)
	sw	s1,100(sp)
	sw	s2,96(sp)
	sw	s3,92(sp)
	sw	s4,88(sp)
	sw	s5,84(sp)
	sw	s6,80(sp)
	sw	s7,76(sp)
	sw	s8,72(sp)
	or	a5,a5,a4
	bne	a5,zero,.L245
	lw	a5,0(a1)
	mv	s3,a0
	mv	s1,a1
	li	s0,-1
	li	s2,123
	li	s7,32
	li	s6,125
	li	s8,30
	li	s4,91
	li	s5,93
.L221:
	bleu	a2,a5,.L246
.L238:
	add	a4,s3,a5
	lbu	a3,0(a4)
	addi	a5,a5,1
	sw	a5,28(sp)
	beq	a3,s2,.L222
	bgtu	a3,s2,.L223
	beq	a3,s4,.L222
	bne	a3,s5,.L225
	addi	a4,s0,-1
	zext.h	a4,a4
	bgtu	a4,s8,.L229
	add	s0,sp,s0
	lbu	a5,32(s0)
	beq	a5,s2,.L225
	beq	a5,s4,.L230
.L225:
	li	a0,2
.L219:
	lw	ra,108(sp)
	lw	s0,104(sp)
	lw	s1,100(sp)
	lw	s2,96(sp)
	lw	s3,92(sp)
	lw	s4,88(sp)
	lw	s5,84(sp)
	lw	s6,80(sp)
	lw	s7,76(sp)
	lw	s8,72(sp)
	addi	sp,sp,112
	jr	ra
.L223:
	bne	a3,s6,.L225
	addi	a4,s0,-1
	zext.h	a4,a4
	bgtu	a4,s8,.L229
	add	s0,sp,s0
	lbu	a5,32(s0)
	bne	a5,s2,.L225
.L230:
	addi	a1,sp,28
	mv	a0,s3
	sw	a2,12(sp)
	sext.h	s0,a4
	sw	a4,8(sp)
	call	skipSpaceAndComma
	lw	a4,8(sp)
	lw	a2,12(sp)
	bne	a0,zero,.L247
	lw	a5,28(sp)
	bgeu	a5,a2,.L221
	add	a4,sp,a4
	lbu	a4,32(a4)
	li	a3,123
	beq	a4,a3,.L248
	li	a3,91
	bne	a4,a3,.L225
	add	a4,s3,a5
	lbu	a3,0(a4)
	li	a4,93
	bne	a3,a4,.L225
	bgtu	a2,a5,.L238
.L246:
	li	a0,0
	j	.L219
.L222:
	addi	s0,s0,1
	sext.h	s0,s0
	bne	s0,s7,.L249
	li	a0,3
	j	.L219
.L229:
	bne	s0,zero,.L225
	lbu	a4,32(sp)
	li	a2,123
	beq	a4,a2,.L250
	addi	a3,a3,-93
	addi	a4,a4,-91
	seqz	a3,a3
	seqz	a4,a4
	and	a3,a3,a4
	beq	a3,zero,.L225
	lw	a5,28(sp)
.L236:
	sw	a5,0(s1)
	li	a0,1
	j	.L219
.L249:
	add	a5,sp,s0
	addi	a1,sp,28
	mv	a0,s3
	sb	a3,32(a5)
	sw	a2,8(sp)
	call	skipScalars
	beq	a0,zero,.L225
.L244:
	lw	a5,28(sp)
	lw	a2,8(sp)
	j	.L221
.L250:
	li	a4,125
	bne	a3,a4,.L225
	j	.L236
.L247:
	add	a4,sp,a4
	lbu	a3,32(a4)
	addi	a1,sp,28
	mv	a0,s3
	sw	a2,8(sp)
	call	skipScalars
	beq	a0,zero,.L225
	j	.L244
.L248:
	add	a4,s3,a5
	lbu	a3,0(a4)
	li	a4,125
	beq	a3,a4,.L221
	j	.L225
.L245:
	lui	a2,%hi(.LANCHOR0+104)
	lui	a3,%hi(.LC2)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+104)
	addi	a3,a3,%lo(.LC2)
	addi	a0,a0,%lo(.LC1)
	li	a1,1465
	call	__assert_func
	.size	skipCollection, .-skipCollection
	.align	2
	.type	nextValue, @function
nextValue:
	addi	sp,sp,-64
	seqz	a5,a2
	sw	s1,52(sp)
	mv	s1,a1
	seqz	a1,a1
	or	a1,a1,a5
	seqz	a5,a0
	sw	ra,60(sp)
	sw	s0,56(sp)
	sw	s2,48(sp)
	sw	s3,44(sp)
	sw	s4,40(sp)
	sw	s5,36(sp)
	or	a5,a5,a1
	bne	a5,zero,.L258
	lw	s0,0(s1)
	addi	a1,sp,28
	mv	s5,a2
	mv	s4,a0
	mv	s2,a3
	mv	s3,a4
	sw	s0,28(sp)
	call	skipAnyScalar
	beq	a0,zero,.L253
.L257:
	lw	a5,28(sp)
	sw	s0,0(s2)
	sub	s0,a5,s0
	sw	s0,0(s3)
	sw	a5,0(s1)
	li	a5,1
.L255:
	lw	ra,60(sp)
	lw	s0,56(sp)
	lw	s1,52(sp)
	lw	s2,48(sp)
	lw	s3,44(sp)
	lw	s4,40(sp)
	lw	s5,36(sp)
	mv	a0,a5
	addi	sp,sp,64
	jr	ra
.L253:
	sw	a0,12(sp)
	mv	a2,s5
	addi	a1,sp,28
	mv	a0,s4
	call	skipCollection
	li	a4,1
	lw	a5,12(sp)
	bne	a0,a4,.L255
	j	.L257
.L258:
	lui	a2,%hi(.LANCHOR0+120)
	lui	a3,%hi(.LC2)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+120)
	addi	a3,a3,%lo(.LC2)
	addi	a0,a0,%lo(.LC1)
	li	a1,1626
	call	__assert_func
	.size	nextValue, .-nextValue
	.align	2
	.type	nextKeyValuePair, @function
nextKeyValuePair:
	addi	sp,sp,-64
	seqz	a7,a1
	sw	s2,48(sp)
	mv	s2,a1
	seqz	a1,a2
	or	a7,a7,a1
	seqz	a1,a0
	sw	ra,60(sp)
	sw	s0,56(sp)
	sw	s1,52(sp)
	sw	s3,44(sp)
	sw	s4,40(sp)
	sw	s5,36(sp)
	sw	s6,32(sp)
	sw	s7,28(sp)
	or	a1,a1,a7
	bne	a1,zero,.L280
	lw	s3,0(s2)
	addi	a1,sp,12
	mv	s0,a2
	mv	s1,a0
	mv	s4,a3
	mv	s5,a4
	mv	s6,a5
	mv	s7,a6
	sw	s3,12(sp)
	call	skipString
	bne	a0,zero,.L281
.L261:
	lw	ra,60(sp)
	lw	s0,56(sp)
	lw	s1,52(sp)
	lw	s2,48(sp)
	lw	s3,44(sp)
	lw	s4,40(sp)
	lw	s5,36(sp)
	lw	s6,32(sp)
	lw	s7,28(sp)
	addi	sp,sp,64
	jr	ra
.L281:
	lw	a4,12(sp)
	addi	a5,s3,1
	sw	a5,0(s4)
	addi	a5,a4,-2
	sub	a5,a5,s3
	li	a1,-8388608
	sw	a5,0(s5)
	addi	a1,a1,-20
	li	a2,23
	bgeu	a4,s0,.L264
.L262:
	add	a3,s1,a4
	lbu	a5,0(a3)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bgtu	a5,a2,.L263
	bext	a5,a1,a5
	bne	a5,zero,.L263
	addi	a4,a4,1
	bgtu	s0,a4,.L262
.L264:
	li	a0,0
	j	.L261
.L263:
	bleu	s0,a4,.L264
	lbu	a3,0(a3)
	li	a5,58
	bne	a3,a5,.L264
	addi	a5,a4,1
	bgeu	a5,s0,.L265
	li	a2,-8388608
	addi	a2,a2,-20
	li	a3,23
.L268:
	add	a4,s1,a5
	lbu	a4,0(a4)
	addi	a4,a4,-9
	andi	a4,a4,0xff
	bleu	a4,a3,.L282
.L265:
	mv	a4,s7
	mv	a3,s6
	mv	a2,s0
	addi	a1,sp,12
	mv	a0,s1
	sw	a5,12(sp)
	call	nextValue
	beq	a0,zero,.L261
	lw	a5,12(sp)
	sw	a5,0(s2)
	j	.L261
.L282:
	bext	a4,a2,a4
	bne	a4,zero,.L265
	addi	a5,a5,1
	bgtu	s0,a5,.L268
	j	.L265
.L280:
	lui	a2,%hi(.LANCHOR0+132)
	lui	a3,%hi(.LC2)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+132)
	addi	a3,a3,%lo(.LC2)
	addi	a0,a0,%lo(.LC1)
	li	a1,1683
	call	__assert_func
	.size	nextKeyValuePair, .-nextKeyValuePair
	.section	.rodata.str1.4
	.align	2
.LC6:
	.string	"( buf != ((void *)0) ) && ( query != ((void *)0) )"
	.align	2
.LC7:
	.string	"( outValue != ((void *)0) ) && ( outValueLength != ((void *)0) )"
	.align	2
.LC8:
	.string	"( max > 0U ) && ( queryLength > 0U )"
	.text
	.align	2
	.type	multiSearch.constprop.0, @function
multiSearch.constprop.0:
	addi	sp,sp,-112
	sw	s7,76(sp)
	mv	s7,a2
	sw	s4,88(sp)
	seqz	a2,a0
	mv	s4,a0
	seqz	a0,s7
	sw	ra,108(sp)
	sw	s0,104(sp)
	sw	s1,100(sp)
	sw	s2,96(sp)
	sw	s3,92(sp)
	sw	s5,84(sp)
	sw	s6,80(sp)
	sw	s8,72(sp)
	sw	s9,68(sp)
	sw	s10,64(sp)
	sw	s11,60(sp)
	or	a2,a2,a0
	sw	a4,12(sp)
	sw	a5,8(sp)
	bne	a2,zero,.L355
	beq	a5,zero,.L356
	seqz	a5,a1
	seqz	a4,a3
	or	a5,a5,a4
	mv	s1,a1
	mv	s6,a3
	bne	a5,zero,.L357
	li	s2,214749184
	li	s10,-8388608
	addi	s2,s2,-820
	addi	s10,s10,-20
	li	s8,0
	li	s3,0
	mv	s11,s7
	li	s9,91
.L286:
	lbu	a5,0(s11)
	beq	a5,s9,.L287
	bleu	s6,s8,.L289
	mv	s0,s8
	li	a4,46
	j	.L288
.L358:
	beq	a5,s9,.L310
	addi	s0,s0,1
	beq	s6,s0,.L309
.L288:
	add	a5,s7,s0
	lbu	a5,0(a5)
	bne	a5,a4,.L358
.L310:
	bleu	s0,s8,.L289
	addi	a5,s6,-1
	beq	a5,s0,.L289
.L309:
	sw	zero,32(sp)
	sw	zero,36(sp)
	sw	zero,40(sp)
	sw	zero,44(sp)
	beq	s1,zero,.L312
	add	s5,s4,s3
	li	a4,0
	li	a2,23
.L316:
	add	a5,s5,a4
	lbu	a3,0(a5)
	addi	a5,a3,-9
	andi	a5,a5,0xff
	bleu	a5,a2,.L313
	bgeu	a4,s1,.L308
	li	a5,123
	beq	a3,a5,.L359
.L308:
	li	a0,4
.L283:
	lw	ra,108(sp)
	lw	s0,104(sp)
	lw	s1,100(sp)
	lw	s2,96(sp)
	lw	s3,92(sp)
	lw	s4,88(sp)
	lw	s5,84(sp)
	lw	s6,80(sp)
	lw	s7,76(sp)
	lw	s8,72(sp)
	lw	s9,68(sp)
	lw	s10,64(sp)
	lw	s11,60(sp)
	addi	sp,sp,112
	jr	ra
.L359:
	addi	a4,a4,1
	sub	s8,s0,s8
	bgeu	a4,s1,.L317
	li	a2,-8388608
	addi	a2,a2,-20
	li	a3,23
.L320:
	add	a5,s5,a4
	lbu	a5,0(a5)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bgtu	a5,a3,.L317
	bext	a5,a2,a5
	bne	a5,zero,.L317
	addi	a4,a4,1
	bltu	a4,s1,.L320
.L317:
	sw	a4,28(sp)
.L321:
	bgeu	a4,s1,.L308
	addi	a6,sp,44
	addi	a5,sp,40
	addi	a4,sp,36
	addi	a3,sp,32
	mv	a2,s1
	addi	a1,sp,28
	mv	a0,s5
	call	nextKeyValuePair
	beq	a0,zero,.L308
	lw	a2,36(sp)
	beq	s8,a2,.L360
.L322:
	mv	a2,s1
	addi	a1,sp,28
	mv	a0,s5
	call	skipSpaceAndComma
	beq	a0,zero,.L308
	lw	a4,28(sp)
	j	.L321
.L313:
	bext	a5,s10,a5
	bne	a5,zero,.L308
	addi	a4,a4,1
	bne	a4,s1,.L316
	j	.L308
.L289:
	li	a0,6
	j	.L283
.L287:
	addi	s8,s8,1
	bleu	s6,s8,.L289
	mv	s5,s8
	li	s0,0
	li	a1,9
	j	.L290
.L361:
	addi	a5,s0,1
	slt	a2,s0,s2
	snez	a5,a5
	sh2add	a6,s0,s0
	and	a5,a5,a2
	sh1add	s0,a6,a4
	bne	a5,zero,.L293
	li	s0,-1
.L293:
	addi	s5,s5,1
	bleu	s6,s5,.L289
.L290:
	add	a5,s7,s5
	lbu	a5,0(a5)
	addi	a4,a5,-48
	andi	a4,a4,0xff
	bleu	a4,a1,.L361
	bgeu	s8,s5,.L289
	li	a4,-1
	beq	s0,a4,.L289
	bleu	s6,s5,.L289
	li	a4,93
	bne	a5,a4,.L289
	beq	s1,zero,.L312
	add	s8,s4,s3
	li	a4,0
	li	a1,23
.L298:
	add	a5,s8,a4
	lbu	a2,0(a5)
	addi	a5,a2,-9
	andi	a5,a5,0xff
	bleu	a5,a1,.L295
	bleu	s1,a4,.L308
	bne	a2,s9,.L308
	addi	s11,a4,1
	bgeu	s11,s1,.L308
	li	a2,-8388608
	addi	a2,a2,-20
	li	a4,23
.L300:
	add	a5,s8,s11
	lbu	a5,0(a5)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bleu	a5,a4,.L362
.L299:
	bgeu	s11,s1,.L308
	sw	zero,4(sp)
	j	.L306
.L354:
	lw	a5,44(sp)
	sub	a4,a5,s11
	sw	a5,40(sp)
	lw	a5,4(sp)
	beq	s0,a5,.L304
	mv	a2,s1
	addi	a1,sp,40
	mv	a0,s8
	call	skipSpaceAndComma
	beq	a0,zero,.L308
	lw	a5,4(sp)
	lw	s11,40(sp)
	addi	a5,a5,1
	sw	a5,4(sp)
	bgeu	s11,s1,.L308
.L306:
	mv	a2,s1
	addi	a1,sp,44
	mv	a0,s8
	sw	s11,44(sp)
	call	skipAnyScalar
	bne	a0,zero,.L354
	mv	a2,s1
	addi	a1,sp,44
	mv	a0,s8
	call	skipCollection
	li	a5,1
	bne	a0,a5,.L308
	j	.L354
.L295:
	bext	a5,s10,a5
	bne	a5,zero,.L308
	addi	a4,a4,1
	bne	a4,s1,.L298
	j	.L308
.L360:
	lw	a1,32(sp)
	li	a5,0
	j	.L324
.L363:
	addi	a5,a5,1
	beq	a2,a5,.L325
.L324:
	add	a3,a1,a5
	add	a3,s5,a3
	add	a4,s11,a5
	lbu	a3,0(a3)
	lbu	a4,0(a4)
	beq	a4,a3,.L363
	bne	a5,a2,.L322
.L325:
	lw	s11,40(sp)
	lw	s1,44(sp)
	mv	s8,s0
.L307:
	add	s3,s3,s11
	bgtu	s6,s8,.L364
.L327:
	lw	a5,12(sp)
	li	a0,1
	sw	s3,0(a5)
	lw	a5,8(sp)
	sw	s1,0(a5)
	j	.L283
.L362:
	bext	a5,a2,a5
	bne	a5,zero,.L299
	addi	s11,s11,1
	bltu	s11,s1,.L300
	j	.L308
.L364:
	add	s11,s7,s8
	lbu	a4,0(s11)
	li	a5,46
	bne	a4,a5,.L286
	addi	s8,s8,1
	bleu	s6,s8,.L327
	add	s11,s7,s8
	j	.L286
.L304:
	addi	s8,s5,1
	mv	s1,a4
	j	.L307
.L312:
	call	skipSpace.part.0
.L357:
	lui	a2,%hi(.LANCHOR0+152)
	lui	a3,%hi(.LC8)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+152)
	addi	a3,a3,%lo(.LC8)
	addi	a0,a0,%lo(.LC1)
	li	a1,1942
	call	__assert_func
.L356:
	lui	a2,%hi(.LANCHOR0+152)
	lui	a3,%hi(.LC7)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+152)
	addi	a3,a3,%lo(.LC7)
	addi	a0,a0,%lo(.LC1)
	li	a1,1941
	call	__assert_func
.L355:
	lui	a2,%hi(.LANCHOR0+152)
	lui	a3,%hi(.LC6)
	lui	a0,%hi(.LC1)
	addi	a2,a2,%lo(.LANCHOR0+152)
	addi	a3,a3,%lo(.LC6)
	addi	a0,a0,%lo(.LC1)
	li	a1,1940
	call	__assert_func
	.size	multiSearch.constprop.0, .-multiSearch.constprop.0
	.align	2
	.globl	JSON_Validate
	.type	JSON_Validate, @function
JSON_Validate:
	beq	a0,zero,.L376
	mv	a3,a0
	li	a0,6
	bne	a1,zero,.L387
	ret
.L387:
	addi	sp,sp,-48
	li	a0,-8388608
	sw	ra,44(sp)
	addi	a0,a0,-20
	li	a4,0
	li	a6,23
.L370:
	add	a5,a3,a4
	lbu	a5,0(a5)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bext	a2,a0,a5
	bleu	a5,a6,.L388
.L368:
	mv	a2,a1
	mv	a0,a3
	addi	a1,sp,28
	sw	a2,12(sp)
	sw	a3,8(sp)
	sw	a4,28(sp)
	call	skipAnyScalar
	lw	a3,8(sp)
	lw	a2,12(sp)
	beq	a0,zero,.L389
.L371:
	lw	a4,28(sp)
	li	a0,1
	bltu	a4,a2,.L390
.L365:
	lw	ra,44(sp)
	addi	sp,sp,48
	jr	ra
.L388:
	bne	a2,zero,.L368
	addi	a4,a4,1
	bne	a1,a4,.L370
	j	.L368
.L376:
	li	a0,5
	ret
.L389:
	mv	a0,a3
	addi	a1,sp,28
	call	skipCollection
	li	a5,1
	lw	a3,8(sp)
	lw	a2,12(sp)
	bne	a0,a5,.L365
	j	.L371
.L390:
	li	a0,-8388608
	addi	a0,a0,-20
	li	a6,23
.L375:
	add	a5,a3,a4
	lbu	a5,0(a5)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bext	a1,a0,a5
	bleu	a5,a6,.L391
.L373:
	lw	ra,44(sp)
	sub	a2,a2,a4
	snez	a2,a2
	addi	a0,a2,1
	addi	sp,sp,48
	jr	ra
.L391:
	bne	a1,zero,.L373
	addi	a4,a4,1
	bgtu	a2,a4,.L375
	j	.L373
	.size	JSON_Validate, .-JSON_Validate
	.align	2
	.globl	JSON_SearchConst
	.type	JSON_SearchConst, @function
JSON_SearchConst:
	addi	sp,sp,-48
	seqz	a7,a0
	seqz	t1,a2
	sw	ra,44(sp)
	or	a7,a7,t1
	sw	zero,12(sp)
	bne	a7,zero,.L395
	seqz	a7,a4
	seqz	t5,a5
	or	a7,a7,t5
	bne	a7,zero,.L395
	seqz	t1,a1
	seqz	t3,a3
	or	t1,t1,t3
	li	a7,6
	bne	t1,zero,.L392
	sw	s2,32(sp)
	mv	s2,a4
	addi	a4,sp,12
	sw	s0,40(sp)
	sw	s1,36(sp)
	sw	s3,28(sp)
	mv	s0,a6
	mv	s3,a5
	mv	s1,a0
	call	multiSearch.constprop.0
	li	a5,1
	mv	a7,a0
	beq	a0,a5,.L415
.L414:
	lw	s0,40(sp)
	lw	ra,44(sp)
	lw	s1,36(sp)
	lw	s2,32(sp)
	lw	s3,28(sp)
	mv	a0,a7
	addi	sp,sp,48
	jr	ra
.L395:
	li	a7,5
.L392:
	lw	ra,44(sp)
	mv	a0,a7
	addi	sp,sp,48
	jr	ra
.L415:
	lw	a3,12(sp)
	li	a2,34
	add	a4,s1,a3
	lbu	a5,0(a4)
	beq	a5,a2,.L397
	addi	a5,a5,-91
	andi	a5,a5,0xff
	li	a3,32
	bgtu	a5,a3,.L398
	lui	a3,%hi(.L401)
	addi	a3,a3,%lo(.L401)
	sh2add	a5,a5,a3
	lw	a5,0(a5)
	jr	a5
	.section	.rodata
	.align	2
	.align	2
.L401:
	.word	.L405
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L404
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L408
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L402
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L398
	.word	.L400
	.text
.L398:
	li	a5,2
.L403:
	sw	a4,0(s2)
	beq	s0,zero,.L414
	sw	a5,0(s0)
	lw	s1,36(sp)
	lw	s0,40(sp)
	lw	s2,32(sp)
	lw	s3,28(sp)
	j	.L392
.L400:
	li	a5,6
	j	.L403
.L402:
	li	a5,3
	j	.L403
.L405:
	li	a5,7
	j	.L403
.L408:
	li	a5,5
	j	.L403
.L404:
	li	a5,4
	j	.L403
.L397:
	lw	a5,0(s3)
	addi	a3,a3,1
	add	a4,s1,a3
	addi	a5,a5,-2
	sw	a5,0(s3)
	mv	a5,a0
	j	.L403
	.size	JSON_SearchConst, .-JSON_SearchConst
	.align	2
	.globl	JSON_SearchT
	.type	JSON_SearchT, @function
JSON_SearchT:
	addi	sp,sp,-48
	seqz	a7,a0
	seqz	t1,a2
	sw	ra,44(sp)
	or	a7,a7,t1
	sw	zero,12(sp)
	bne	a7,zero,.L417
	seqz	a7,a4
	seqz	t5,a5
	or	a7,a7,t5
	bne	a7,zero,.L417
	seqz	t1,a1
	seqz	t3,a3
	or	t1,t1,t3
	li	a7,6
	bne	t1,zero,.L416
	sw	s2,32(sp)
	mv	s2,a4
	addi	a4,sp,12
	sw	s0,40(sp)
	sw	s1,36(sp)
	sw	s3,28(sp)
	mv	s0,a6
	mv	s3,a5
	mv	s1,a0
	call	multiSearch.constprop.0
	li	a5,1
	mv	a7,a0
	beq	a0,a5,.L435
.L434:
	lw	s0,40(sp)
	lw	ra,44(sp)
	lw	s1,36(sp)
	lw	s2,32(sp)
	lw	s3,28(sp)
	mv	a0,a7
	addi	sp,sp,48
	jr	ra
.L417:
	li	a7,5
.L416:
	lw	ra,44(sp)
	mv	a0,a7
	addi	sp,sp,48
	jr	ra
.L435:
	lw	a3,12(sp)
	li	a2,34
	add	a4,s1,a3
	lbu	a5,0(a4)
	beq	a5,a2,.L420
	addi	a5,a5,-91
	andi	a5,a5,0xff
	li	a3,32
	bgtu	a5,a3,.L421
	lui	a3,%hi(.L424)
	addi	a3,a3,%lo(.L424)
	sh2add	a5,a5,a3
	lw	a5,0(a5)
	jr	a5
	.section	.rodata
	.align	2
	.align	2
.L424:
	.word	.L428
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L427
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L431
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L425
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L421
	.word	.L423
	.text
.L421:
	li	a5,2
.L426:
	sw	a4,0(s2)
	beq	s0,zero,.L434
	sw	a5,0(s0)
	lw	s1,36(sp)
	lw	s0,40(sp)
	lw	s2,32(sp)
	lw	s3,28(sp)
	j	.L416
.L423:
	li	a5,6
	j	.L426
.L425:
	li	a5,3
	j	.L426
.L428:
	li	a5,7
	j	.L426
.L431:
	li	a5,5
	j	.L426
.L427:
	li	a5,4
	j	.L426
.L420:
	lw	a5,0(s3)
	addi	a3,a3,1
	add	a4,s1,a3
	addi	a5,a5,-2
	sw	a5,0(s3)
	mv	a5,a0
	j	.L426
	.size	JSON_SearchT, .-JSON_SearchT
	.align	2
	.globl	JSON_Iterate
	.type	JSON_Iterate, @function
JSON_Iterate:
	addi	sp,sp,-48
	seqz	a5,a0
	seqz	a6,a2
	sw	ra,44(sp)
	sw	zero,16(sp)
	sw	zero,20(sp)
	sw	zero,24(sp)
	sw	zero,28(sp)
	or	a5,a5,a6
	bne	a5,zero,.L437
	seqz	a5,a3
	seqz	a6,a4
	or	a5,a5,a6
	bne	a5,zero,.L437
	beq	a1,zero,.L440
	lw	a6,0(a2)
	bgeu	a6,a1,.L440
	lw	a5,0(a3)
	bgtu	a5,a1,.L440
	li	t1,-8388608
	addi	t1,t1,-20
	li	a7,23
.L443:
	add	a5,a0,a6
	lbu	a5,0(a5)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bleu	a5,a7,.L479
.L442:
	sw	a6,0(a2)
	lw	a5,0(a3)
	bleu	a5,a6,.L464
.L445:
	bleu	a1,a6,.L450
	add	a6,a0,a6
	lbu	a5,0(a6)
	mv	t1,a4
	li	a4,91
	mv	t3,a3
	mv	a2,a1
	mv	a7,a0
	beq	a5,a4,.L451
	li	a4,123
	li	a0,2
	bne	a5,a4,.L436
	sw	a1,8(sp)
	mv	a0,a7
	mv	a1,t3
	addi	a6,sp,28
	addi	a5,sp,24
	addi	a4,sp,20
	addi	a3,sp,16
	sw	t1,12(sp)
	sw	t3,4(sp)
	sw	a7,0(sp)
	call	nextKeyValuePair
	lw	a7,0(sp)
	lw	t3,4(sp)
	lw	a2,8(sp)
	lw	t1,12(sp)
	beq	a0,zero,.L450
	sw	s0,40(sp)
	lw	a6,16(sp)
	lw	s0,20(sp)
.L453:
	mv	a1,t3
	mv	a0,a7
	sw	t1,8(sp)
	sw	a6,4(sp)
	sw	a7,0(sp)
	call	skipSpaceAndComma
	lw	a3,24(sp)
	lw	a7,0(sp)
	li	a1,34
	lw	a2,28(sp)
	add	a4,a7,a3
	lbu	a5,0(a4)
	lw	a6,4(sp)
	lw	t1,8(sp)
	beq	a5,a1,.L454
	addi	a5,a5,-91
	andi	a5,a5,0xff
	li	a3,32
	bgtu	a5,a3,.L455
	lui	a3,%hi(.L458)
	addi	a3,a3,%lo(.L458)
	sh2add	a5,a5,a3
	lw	a5,0(a5)
	jr	a5
	.section	.rodata
	.align	2
	.align	2
.L458:
	.word	.L462
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L461
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L466
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L459
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L455
	.word	.L457
	.text
.L437:
	li	a0,5
.L436:
	lw	ra,44(sp)
	addi	sp,sp,48
	jr	ra
.L440:
	lw	ra,44(sp)
	li	a0,6
	addi	sp,sp,48
	jr	ra
.L479:
	bext	a5,t1,a5
	bne	a5,zero,.L442
	addi	a6,a6,1
	bgtu	a1,a6,.L443
	sw	a6,0(a2)
	lw	a5,0(a3)
	bltu	a6,a5,.L450
.L464:
	addi	a6,a6,1
	sw	a6,0(a3)
	bleu	a1,a6,.L446
	li	t1,-8388608
	addi	t1,t1,-20
	li	a7,23
.L449:
	add	a5,a0,a6
	lbu	a5,0(a5)
	addi	a5,a5,-9
	andi	a5,a5,0xff
	bleu	a5,a7,.L480
.L446:
	sw	a6,0(a3)
	lw	a6,0(a2)
	j	.L445
.L451:
	sw	a1,8(sp)
	addi	a4,sp,28
	mv	a1,t3
	addi	a3,sp,24
	sw	s0,40(sp)
	sw	t1,12(sp)
	sw	t3,4(sp)
	sw	a0,0(sp)
	call	nextValue
	lw	a7,0(sp)
	lw	t3,4(sp)
	lw	a2,8(sp)
	lw	t1,12(sp)
	li	s0,0
	li	a6,0
	bne	a0,zero,.L453
	lw	s0,40(sp)
.L450:
	li	a0,4
	j	.L436
.L455:
	li	a3,2
.L460:
	li	a5,0
	beq	a6,zero,.L463
	add	a5,a7,a6
.L463:
	sw	s0,4(t1)
	sw	a5,0(t1)
	lw	s0,40(sp)
	sw	a4,8(t1)
	sw	a2,12(t1)
	sw	a3,16(t1)
	li	a0,1
	j	.L436
.L462:
	li	a3,7
	j	.L460
.L457:
	li	a3,6
	j	.L460
.L459:
	li	a3,3
	j	.L460
.L466:
	li	a3,5
	j	.L460
.L461:
	li	a3,4
	j	.L460
.L480:
	bext	a5,t1,a5
	bne	a5,zero,.L446
	addi	a6,a6,1
	bgtu	a1,a6,.L449
	j	.L446
.L454:
	addi	a3,a3,1
	add	a4,a7,a3
	addi	a2,a2,-2
	li	a3,1
	j	.L460
	.size	JSON_Iterate, .-JSON_Iterate
	.section	.rodata
	.align	2
	.set	.LANCHOR0,. + 0
	.type	__func__.22, @object
	.size	__func__.22, 17
__func__.22:
	.string	"skipOneHexEscape"
	.zero	3
	.type	__func__.25, @object
	.size	__func__.25, 11
__func__.25:
	.string	"skipString"
	.zero	1
	.type	__func__.19, @object
	.size	__func__.19, 13
__func__.19:
	.string	"shortestUTF8"
	.zero	3
	.type	__func__.7, @object
	.size	__func__.7, 10
__func__.7:
	.string	"skipSpace"
	.zero	2
	.type	__func__.11, @object
	.size	__func__.11, 18
__func__.11:
	.string	"skipSpaceAndComma"
	.zero	2
	.type	__func__.18, @object
	.size	__func__.18, 12
__func__.18:
	.string	"skipLiteral"
	.type	__func__.10, @object
	.size	__func__.10, 12
__func__.10:
	.string	"skipScalars"
	.type	__func__.12, @object
	.size	__func__.12, 15
__func__.12:
	.string	"skipCollection"
	.zero	1
	.type	__func__.4, @object
	.size	__func__.4, 10
__func__.4:
	.string	"nextValue"
	.zero	2
	.type	__func__.1, @object
	.size	__func__.1, 17
__func__.1:
	.string	"nextKeyValuePair"
	.zero	3
	.type	__func__.6, @object
	.size	__func__.6, 12
__func__.6:
	.string	"multiSearch"
	.section	.srodata,"a"
	.align	2
	.type	__func__.17, @object
	.size	__func__.17, 7
__func__.17:
	.string	"strnEq"
	.ident	"GCC: (g6afcc4f6d) 16.1.0"
	.section	.note.GNU-stack,"",@progbits
