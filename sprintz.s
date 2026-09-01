	.file	"sprintz.c"
	.option nopic
	.attribute arch, "rv32i2p1"
	.attribute unaligned_access, 0
	.attribute stack_align, 16
	.text
	.align	2
	.globl	deltaEncoding
	.type	deltaEncoding, @function
deltaEncoding:
	lh	a5,0(a0)
	sh	a5,0(a2)
	lh	a4,2(a0)
	li	a5,1
	sh	a4,2(a2)
	lh	a4,4(a0)
	sh	a4,4(a2)
	ble	a1,a5,.L1
	slli	a5,a1,1
	add	a3,a5,a1
	slli	a3,a3,1
	add	a3,a2,a3
	addi	a2,a2,6
.L3:
	lhu	a4,0(a0)
	lhu	a5,6(a0)
	addi	a2,a2,6
	addi	a0,a0,6
	sub	a5,a5,a4
	sh	a5,-6(a2)
	lhu	a4,-4(a0)
	lhu	a5,2(a0)
	sub	a5,a5,a4
	sh	a5,-4(a2)
	lhu	a5,4(a0)
	lhu	a4,-2(a0)
	sub	a5,a5,a4
	sh	a5,-2(a2)
	bne	a3,a2,.L3
.L1:
	ret
	.size	deltaEncoding, .-deltaEncoding
	.align	2
	.globl	zigzagEncoding
	.type	zigzagEncoding, @function
zigzagEncoding:
	ble	a1,zero,.L6
	slli	a5,a1,1
	add	a5,a5,a1
	slli	a5,a5,1
	add	a3,a0,a5
.L8:
	lh	a5,0(a0)
	addi	a0,a0,6
	addi	a2,a2,6
	slli	a4,a5,1
	srai	a5,a5,15
	xor	a5,a4,a5
	sh	a5,-6(a2)
	lh	a5,-4(a0)
	slli	a4,a5,1
	srai	a5,a5,15
	xor	a5,a4,a5
	sh	a5,-4(a2)
	lh	a5,-2(a0)
	slli	a4,a5,1
	srai	a5,a5,15
	xor	a5,a4,a5
	sh	a5,-2(a2)
	bne	a0,a3,.L8
.L6:
	ret
	.size	zigzagEncoding, .-zigzagEncoding
	.align	2
	.globl	getBitLength
	.type	getBitLength, @function
getBitLength:
	lhu	a6,14(a0)
	lhu	t6,12(a0)
	lhu	a3,2(a0)
	lhu	a2,18(a0)
	lhu	a7,0(a0)
	lhu	t0,16(a0)
	lhu	t5,22(a0)
	slli	a6,a6,16
	or	a6,a6,t6
	lhu	a5,6(a0)
	lhu	t6,20(a0)
	lhu	t1,4(a0)
	lhu	a4,10(a0)
	lhu	t4,26(a0)
	slli	a3,a3,16
	slli	a2,a2,16
	or	a2,a2,t0
	lhu	t3,30(a0)
	lhu	t0,24(a0)
	or	a3,a3,a7
	slli	t5,t5,16
	lhu	a7,8(a0)
	or	t5,t5,t6
	slli	a5,a5,16
	lhu	t6,28(a0)
	or	a5,a5,t1
	slli	a4,a4,16
	lhu	t1,34(a0)
	slli	t4,t4,16
	or	a4,a4,a7
	or	a3,a3,a6
	lhu	a7,38(a0)
	lhu	a6,42(a0)
	or	t4,t4,t0
	or	a5,a5,a2
	lhu	t0,32(a0)
	lhu	a2,46(a0)
	slli	t3,t3,16
	or	t3,t3,t6
	or	a4,a4,t5
	lhu	t6,36(a0)
	lhu	t5,40(a0)
	lhu	a0,44(a0)
	slli	t1,t1,16
	slli	a7,a7,16
	slli	a6,a6,16
	or	t1,t1,t0
	slli	a2,a2,16
	or	a2,a2,a0
	or	a6,a6,t5
	or	a3,a3,t4
	or	a7,a7,t6
	or	a5,a5,t3
	or	a4,a4,t1
	or	a3,a3,a7
	or	a5,a5,a6
	or	a4,a4,a2
	srai	a0,a3,16
	srai	a6,a5,16
	srai	a2,a4,16
	addi	sp,sp,-16
	or	a0,a0,a4
	or	a2,a2,a5
	or	a6,a6,a3
	sh	a0,10(sp)
	sh	a2,12(sp)
	sh	a6,8(sp)
	addi	a0,a1,6
	addi	a2,sp,8
.L11:
	lh	a4,0(a2)
	ble	a4,zero,.L15
	lhu	a5,0(a1)
	addi	a5,a5,1
.L12:
	srai	a4,a4,1
	mv	a3,a5
	addi	a5,a5,1
	bne	a4,zero,.L12
	sh	a3,0(a1)
	sh	zero,0(a2)
.L15:
	addi	a1,a1,2
	addi	a2,a2,2
	bne	a1,a0,.L11
	addi	sp,sp,16
	jr	ra
	.size	getBitLength, .-getBitLength
	.align	2
	.globl	bitWrite
	.type	bitWrite, @function
bitWrite:
	ble	a3,zero,.L18
	addi	a1,a1,-1
	add	a1,a1,a3
	li	t3,7
	addi	a3,a3,-1
	li	t1,1
	li	a7,-1
.L21:
	sub	a5,a1,a3
	srai	a6,a5,31
	andi	a4,a6,7
	srli	a6,a6,29
	add	a4,a4,a5
	add	a5,a5,a6
	andi	a5,a5,7
	sub	a5,a5,a6
	sra	a6,a2,a3
	srai	a4,a4,3
	sub	a5,t3,a5
	andi	a6,a6,1
	add	a4,a0,a4
	sll	a5,t1,a5
	addi	a3,a3,-1
	beq	a6,zero,.L20
	lbu	a6,0(a4)
	or	a5,a5,a6
	sb	a5,0(a4)
.L20:
	bne	a3,a7,.L21
.L18:
	ret
	.size	bitWrite, .-bitWrite
	.align	2
	.globl	getRowBytes
	.type	getRowBytes, @function
getRowBytes:
	lh	a4,0(a0)
	lh	a3,2(a0)
	lh	a5,4(a0)
	add	a4,a4,a3
	add	a5,a5,a4
	addi	a5,a5,7
	srai	a0,a5,31
	andi	a0,a0,7
	add	a0,a0,a5
	srai	a0,a0,3
	ret
	.size	getRowBytes, .-getRowBytes
	.align	2
	.globl	rowPacking
	.type	rowPacking, @function
rowPacking:
	lh	a6,0(a1)
	lh	a4,2(a1)
	lh	a5,4(a1)
	addi	sp,sp,-16
	add	a4,a4,a6
	add	a5,a5,a4
	addi	a5,a5,7
	sw	s1,8(sp)
	srai	s1,a5,31
	andi	s1,s1,7
	add	s1,s1,a5
	sw	s0,12(sp)
	sw	s2,4(sp)
	mv	s0,a1
	srai	s1,s1,3
	addi	s2,a0,48
	addi	a1,a1,6
	li	t5,7
	li	t4,1
	li	t3,-1
.L28:
	mv	t6,s0
	mv	t2,a0
	li	t0,0
.L34:
	mv	a5,a6
	ble	a6,zero,.L29
	lh	t1,0(t2)
	add	a7,t0,a6
	addi	a7,a7,-1
	addi	a6,a6,-1
.L31:
	sub	a5,a7,a6
	srai	a3,a5,31
	andi	a4,a3,7
	srli	a3,a3,29
	add	a4,a4,a5
	add	a5,a5,a3
	andi	a5,a5,7
	sub	a5,a5,a3
	sra	a3,t1,a6
	srai	a4,a4,3
	sub	a5,t5,a5
	andi	a3,a3,1
	add	a4,a2,a4
	sll	a5,t4,a5
	addi	a6,a6,-1
	beq	a3,zero,.L30
	lbu	a3,0(a4)
	or	a5,a5,a3
	sb	a5,0(a4)
.L30:
	bne	a6,t3,.L31
	lh	a5,0(t6)
.L29:
	addi	t6,t6,2
	beq	t6,a1,.L40
	lh	a6,0(t6)
	addi	t2,t2,2
	add	t0,t0,a5
	j	.L34
.L40:
	addi	a0,a0,6
	beq	s2,a0,.L27
	lh	a6,0(s0)
	add	a2,a2,s1
	j	.L28
.L27:
	lw	s0,12(sp)
	lw	s1,8(sp)
	lw	s2,4(sp)
	addi	sp,sp,16
	jr	ra
	.size	rowPacking, .-rowPacking
	.align	2
	.globl	bitPacking
	.type	bitPacking, @function
bitPacking:
	li	a5,7
	ble	a1,a5,.L51
	addi	sp,sp,-112
	sw	s2,96(sp)
	li	s2,4096
	sw	s0,104(sp)
	sw	s1,100(sp)
	sw	s3,92(sp)
	sw	s4,88(sp)
	sw	s5,84(sp)
	sw	s6,80(sp)
	sw	ra,108(sp)
	sw	s7,76(sp)
	sw	s8,72(sp)
	sw	s9,68(sp)
	mv	s6,a2
	srai	s1,a1,3
	mv	s0,a0
	addi	s2,s2,-256
	li	s5,0
	li	s3,0
	addi	s4,sp,14
.L43:
	lh	a7,6(s0)
	lh	a6,0(s0)
	lh	s7,12(s0)
	lh	t2,2(s0)
	lh	t0,4(s0)
	lh	t6,8(s0)
	lh	t1,10(s0)
	lh	a0,14(s0)
	lh	t4,18(s0)
	lh	t5,24(s0)
	lh	a3,30(s0)
	lh	a1,16(s0)
	lh	t3,20(s0)
	lh	a2,22(s0)
	lh	a4,26(s0)
	lh	a5,28(s0)
	sh	a6,16(sp)
	or	a6,a6,a7
	sh	a7,22(sp)
	sh	s7,28(sp)
	or	a7,s7,a6
	or	s8,t2,t6
	or	s7,t0,t1
	or	a6,a0,s8
	sh	t4,34(sp)
	sh	t5,40(sp)
	sh	a3,46(sp)
	sh	a0,30(sp)
	sh	a1,32(sp)
	sh	t3,36(sp)
	or	a1,a1,s7
	sh	a2,38(sp)
	sh	a4,42(sp)
	sh	a5,44(sp)
	sh	t2,18(sp)
	sh	t0,20(sp)
	sh	t6,24(sp)
	sh	t1,26(sp)
	lh	t1,32(s0)
	lh	a0,34(s0)
	or	t4,t4,a7
	or	t3,t3,a6
	or	a2,a2,a1
	lh	a7,36(s0)
	lh	a1,40(s0)
	lh	a6,38(s0)
	or	t5,t5,t4
	or	a4,a4,t3
	lh	t4,42(s0)
	lh	t3,44(s0)
	or	a5,a5,a2
	lh	a2,46(s0)
	or	a3,a3,t5
	or	a4,t1,a4
	or	a5,a0,a5
	or	a5,a1,a5
	or	a3,a7,a3
	or	a4,a6,a4
	or	a3,t4,a3
	or	a4,t3,a4
	or	a5,a2,a5
	sh	a3,8(sp)
	sh	a1,56(sp)
	sh	t1,48(sp)
	sw	zero,0(sp)
	sh	zero,4(sp)
	sh	a7,52(sp)
	sh	t4,58(sp)
	sh	a6,54(sp)
	sh	a4,10(sp)
	sh	t3,60(sp)
	sh	a0,50(sp)
	sh	a5,12(sp)
	sh	a2,62(sp)
	addi	a3,sp,8
	mv	a1,sp
.L48:
	lh	a4,0(a3)
	ble	a4,zero,.L47
	lh	a5,0(a1)
.L44:
	addi	a5,a5,1
	slli	a5,a5,16
	srai	a4,a4,1
	srai	a5,a5,16
	bne	a4,zero,.L44
	sh	a5,0(a1)
	sh	zero,0(a3)
.L47:
	addi	a3,a3,2
	addi	a1,a1,2
	bne	s4,a3,.L48
	lh	s9,2(sp)
	lh	s7,4(sp)
	lh	s8,0(sp)
	slli	a5,s9,8
	slli	a4,s7,4
	andi	a4,a4,255
	and	a5,a5,s2
	or	a5,a5,a4
	slli	a4,s8,12
	or	a5,a5,a4
	srai	a3,a5,8
	add	a4,s6,s3
	addi	a2,s3,2
	add	s8,s8,s9
	sb	a5,1(a4)
	sb	a3,0(a4)
	add	a2,s6,a2
	mv	a1,sp
	addi	a0,sp,16
	add	s7,s7,s8
	addi	s7,s7,7
	call	rowPacking
	srai	a5,s7,31
	andi	a5,a5,7
	add	a5,a5,s7
	andi	a5,a5,-8
	addi	a5,a5,2
	addi	s5,s5,1
	addi	s0,s0,48
	add	s3,s3,a5
	blt	s5,s1,.L43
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
	addi	sp,sp,112
	jr	ra
.L51:
	ret
	.size	bitPacking, .-bitPacking
	.section	.text.startup,"ax",@progbits
	.align	2
	.globl	main
	.type	main, @function
main:
	addi	sp,sp,-16
	sw	ra,12(sp)
	li	a5,500
	li	a4,564
.L55:
	sb	zero,0(a5)
	addi	a5,a5,1
	bne	a5,a4,.L55
	li	a3,131072
	li	a2,1
	li	a0,-1
	li	a1,-65536
	li	a4,65536
	lui	a5,%hi(.LANCHOR0)
	li	t3,65536
	li	t1,131072
	li	t6,131072
	addi	a5,a5,%lo(.LANCHOR0)
	mv	a6,a4
	li	a7,2
	add	a4,a4,a2
	add	t0,a3,a0
	mv	t2,a1
	addi	t3,t3,123
	add	a1,a1,a2
	addi	t1,t1,-3
	addi	t6,t6,246
	sw	t3,0(a5)
	sw	t1,48(a5)
	sw	a2,8(a5)
	add	t1,a3,a2
	sw	a2,16(a5)
	sw	a2,20(a5)
	sw	a2,56(a5)
	sw	a2,72(a5)
	sw	a1,32(a5)
	sw	a1,44(a5)
	sw	a0,76(a5)
	sw	a0,84(a5)
	sw	a0,88(a5)
	add	t4,a6,a7
	add	t3,a3,a7
	sw	zero,4(a5)
	sw	zero,64(a5)
	sw	zero,100(a5)
	sw	t2,60(a5)
	sw	t6,96(a5)
	sw	a6,12(a5)
	sw	a6,24(a5)
	sw	a6,28(a5)
	sw	a6,52(a5)
	sw	a6,68(a5)
	sw	a4,36(a5)
	sw	a4,40(a5)
	sw	a3,108(a5)
	sw	a3,120(a5)
	sw	a3,124(a5)
	sw	t0,80(a5)
	sw	t0,92(a5)
	sw	a7,104(a5)
	sw	a7,112(a5)
	sw	a7,116(a5)
	addi	t5,a3,5
	addi	a0,a5,96
	li	a2,500
	li	a1,16
	sw	t4,128(a5)
	sw	t4,140(a5)
	sw	a3,148(a5)
	sw	a7,152(a5)
	sw	a6,156(a5)
	sw	zero,160(a5)
	sw	a3,164(a5)
	sw	a7,168(a5)
	sw	a4,172(a5)
	sw	a4,180(a5)
	sw	a4,184(a5)
	sw	t5,144(a5)
	sw	t3,132(a5)
	sw	t3,136(a5)
	sw	t1,176(a5)
	sw	t1,188(a5)
	call	bitPacking
	lw	ra,12(sp)
	li	a0,0
	addi	sp,sp,16
	jr	ra
	.size	main, .-main
	.bss
	.align	2
	.set	.LANCHOR0,. + 0
	.type	deltaOutput.1, @object
	.size	deltaOutput.1, 96
deltaOutput.1:
	.zero	96
	.type	zigzagOutput.0, @object
	.size	zigzagOutput.0, 96
zigzagOutput.0:
	.zero	96
	.ident	"GCC: (g6afcc4f6d) 16.1.0"
	.section	.note.GNU-stack,"",@progbits
