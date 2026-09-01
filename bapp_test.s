	.file	"bapp_test.c"
	.option nopic
	.attribute arch, "rv32i2p1_b1p0_zba1p0_zbb1p0_zbs1p0"
	.attribute unaligned_access, 0
	.attribute stack_align, 16
	.text
	.align	2
	.globl	bapp_test
	.type	bapp_test, @function
bapp_test:
	addi	sp,sp,-16
	sw	a1,12(sp)
	lw	a5,12(sp)
	slli	a0,a0,1
	srli	a5,a5,31
	or	a0,a0,a5
	addi	sp,sp,16
	jr	ra
	.size	bapp_test, .-bapp_test
	.ident	"GCC: (g6afcc4f6d) 16.1.0"
	.section	.note.GNU-stack,"",@progbits
