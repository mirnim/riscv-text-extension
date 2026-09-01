	.file	"png_decoder.c"
	.option nopic
	.attribute arch, "rv32i2p1_b1p0_zba1p0_zbb1p0_zbs1p0"
	.attribute unaligned_access, 0
	.attribute stack_align, 16
	.text
	.align	2
	.globl	check_png_signature
	.type	check_png_signature, @function
check_png_signature:
	lbu	a4,0(a0)
	li	a5,137
	bne	a4,a5,.L2
	lbu	a4,1(a0)
	li	a5,80
	bne	a4,a5,.L2
	lbu	a4,2(a0)
	li	a5,78
	bne	a4,a5,.L2
	lbu	a4,3(a0)
	li	a5,71
	bne	a4,a5,.L2
	lbu	a4,4(a0)
	li	a5,13
	bne	a4,a5,.L2
	lbu	a4,5(a0)
	li	a5,10
	bne	a4,a5,.L2
	lbu	a4,6(a0)
	li	a5,26
	bne	a4,a5,.L2
	lbu	a0,7(a0)
	addi	a0,a0,-10
	seqz	a0,a0
	ret
.L2:
	li	a0,0
	ret
	.size	check_png_signature, .-check_png_signature
	.align	2
	.globl	read_big_endian
	.type	read_big_endian, @function
read_big_endian:
	lbu	a4,1(a0)
	lbu	a3,0(a0)
	lbu	a5,2(a0)
	lbu	a0,3(a0)
	slli	a4,a4,8
	or	a4,a4,a3
	slli	a5,a5,16
	or	a5,a5,a4
	slli	a0,a0,24
	or	a0,a0,a5
	rev8	a0,a0
	ret
	.size	read_big_endian, .-read_big_endian
	.align	2
	.globl	read_chunk
	.type	read_chunk, @function
read_chunk:
	add	a4,a1,a2
	lbu	a6,1(a4)
	lbu	a7,0(a4)
	lbu	a3,2(a4)
	lbu	a5,3(a4)
	slli	a6,a6,8
	or	a6,a6,a7
	slli	a3,a3,16
	or	a3,a3,a6
	slli	a5,a5,24
	addi	a2,a2,8
	or	a5,a5,a3
	add	a1,a1,a2
	rev8	a5,a5
	add	t3,a1,a5
	lbu	t1,5(a4)
	lbu	a7,1(t3)
	lbu	t5,4(a4)
	lbu	a6,6(a4)
	lbu	t4,0(t3)
	lbu	a2,2(t3)
	lbu	a3,7(a4)
	lbu	a4,3(t3)
	slli	t1,t1,8
	slli	a7,a7,8
	or	t1,t1,t5
	or	a7,a7,t4
	slli	a6,a6,16
	slli	a2,a2,16
	or	a6,a6,t1
	or	a2,a2,a7
	slli	a3,a3,24
	slli	a4,a4,24
	or	a3,a3,a6
	or	a4,a4,a2
	rev8	a3,a3
	rev8	a4,a4
	sw	a5,0(a0)
	sw	a1,8(a0)
	sw	a3,4(a0)
	sw	a4,12(a0)
	ret
	.size	read_chunk, .-read_chunk
	.align	2
	.globl	read_IHDR
	.type	read_IHDR, @function
read_IHDR:
	lw	a5,8(a1)
	lbu	t4,1(a5)
	lbu	a2,0(a5)
	lbu	t3,5(a5)
	lbu	t1,2(a5)
	lbu	t6,4(a5)
	lbu	a7,6(a5)
	lbu	a6,9(a5)
	lbu	a3,3(a5)
	lbu	a4,7(a5)
	lbu	t5,8(a5)
	lbu	a1,10(a5)
	slli	t4,t4,8
	or	t4,t4,a2
	slli	t3,t3,8
	lbu	a2,11(a5)
	or	t3,t3,t6
	slli	t1,t1,16
	slli	a7,a7,16
	slli	a6,a6,8
	or	a7,a7,t3
	or	t1,t1,t4
	lbu	t3,12(a5)
	slli	a4,a4,24
	or	a6,a6,t5
	slli	a3,a3,24
	slli	a1,a1,16
	or	a3,a3,t1
	or	a5,a4,a7
	or	a1,a1,a6
	slli	a2,a2,24
	rev8	a4,a3
	rev8	a5,a5
	or	a3,a2,a1
	sw	a4,0(a0)
	sw	a5,4(a0)
	sw	a3,8(a0)
	sb	t3,12(a0)
	ret
	.size	read_IHDR, .-read_IHDR
	.align	2
	.globl	read_IDAT
	.type	read_IDAT, @function
read_IDAT:
	mv	a4,a1
	mv	a5,a2
	lw	a1,8(a0)
	lw	a2,0(a0)
	add	a0,a4,a5
	tail	memcpy
	.size	read_IDAT, .-read_IDAT
	.section	.rodata.str1.4,"aMS",@progbits,1
	.align	2
.LC0:
	.string	"ZLIB HEADER: %02X %02X\n"
	.align	2
.LC1:
	.string	"Unsupported ZLIB header. Only 0x78 is supported."
	.text
	.align	2
	.globl	parse_zlib_header
	.type	parse_zlib_header, @function
parse_zlib_header:
	lw	a5,0(a0)
	addi	sp,sp,-16
	sw	s0,8(sp)
	sw	ra,12(sp)
	lbu	a2,1(a5)
	lbu	a1,0(a5)
	mv	s0,a0
	lui	a0,%hi(.LC0)
	addi	a0,a0,%lo(.LC0)
	call	printf
	lw	a5,0(s0)
	li	a4,120
	lbu	a3,0(a5)
	bne	a3,a4,.L13
	addi	a5,a5,2
	lw	ra,12(sp)
	sw	a5,0(s0)
	lw	s0,8(sp)
	addi	sp,sp,16
	jr	ra
.L13:
	lw	s0,8(sp)
	lw	ra,12(sp)
	lui	a0,%hi(.LC1)
	addi	a0,a0,%lo(.LC1)
	addi	sp,sp,16
	tail	puts
	.size	parse_zlib_header, .-parse_zlib_header
	.align	2
	.globl	bit_reader_init
	.type	bit_reader_init, @function
bit_reader_init:
	sw	zero,8(a0)
	sw	zero,12(a0)
	sw	a1,0(a0)
	sw	a2,4(a0)
	ret
	.size	bit_reader_init, .-bit_reader_init
	.align	2
	.globl	bit_reader_read_bit
	.type	bit_reader_read_bit, @function
bit_reader_read_bit:
	lw	a4,8(a0)
	lw	a3,4(a0)
	mv	a5,a0
	bgeu	a4,a3,.L19
	lw	a3,0(a0)
	lw	a2,12(a0)
	li	a1,8
	add	a3,a3,a4
	lbu	a0,0(a3)
	addi	a3,a2,1
	bext	a0,a0,a2
	beq	a3,a1,.L17
	sw	a3,12(a5)
	ret
.L19:
	li	a0,-1
	ret
.L17:
	addi	a4,a4,1
	sw	a4,8(a5)
	sw	zero,12(a5)
	ret
	.size	bit_reader_read_bit, .-bit_reader_read_bit
	.align	2
	.globl	bit_reader_read_bits
	.type	bit_reader_read_bits, @function
bit_reader_read_bits:
	mv	a3,a0
	ble	a1,zero,.L25
	lw	t1,4(a0)
	lw	a2,8(a0)
	li	a4,0
	li	a0,0
	li	t3,8
.L24:
	bleu	t1,a2,.L26
	lw	a5,0(a3)
	lw	a6,12(a3)
	add	a5,a5,a2
	lbu	a5,0(a5)
	addi	a7,a6,1
	bext	a5,a5,a6
	beq	a7,t3,.L22
	sw	a7,12(a3)
.L23:
	sll	a5,a5,a4
	addi	a4,a4,1
	or	a0,a0,a5
	bne	a1,a4,.L24
	ret
.L22:
	addi	a2,a2,1
	sw	a2,8(a3)
	sw	zero,12(a3)
	j	.L23
.L26:
	li	a0,-1
	ret
.L25:
	li	a0,0
	ret
	.size	bit_reader_read_bits, .-bit_reader_read_bits
	.align	2
	.globl	bit_reader_align_to_byte
	.type	bit_reader_align_to_byte, @function
bit_reader_align_to_byte:
	lw	a5,12(a0)
	beq	a5,zero,.L28
	lw	a5,8(a0)
	sw	zero,12(a0)
	addi	a5,a5,1
	sw	a5,8(a0)
.L28:
	ret
	.size	bit_reader_align_to_byte, .-bit_reader_align_to_byte
	.section	.rodata.str1.4
	.align	2
.LC2:
	.string	"BFINAL = %d\n"
	.align	2
.LC3:
	.string	"BTYPE  = %d\n"
	.align	2
.LC4:
	.string	"Unsupported BTYPE: %d. Only BTYPE 2 (dynamic Huffman codes) is supported.\n"
	.align	2
.LC5:
	.string	"HLIT   = %d\n"
	.align	2
.LC6:
	.string	"HDIST  = %d\n"
	.align	2
.LC7:
	.string	"HCLEN  = %d\n"
	.text
	.align	2
	.globl	read_deflate_block_header
	.type	read_deflate_block_header, @function
read_deflate_block_header:
	lw	a5,8(a1)
	lw	a3,4(a1)
	addi	sp,sp,-32
	sw	s4,8(sp)
	sw	ra,28(sp)
	sw	s0,24(sp)
	sw	s1,20(sp)
	sw	s2,16(sp)
	sw	s3,12(sp)
	sw	s5,4(sp)
	mv	s4,a0
	bgeu	a5,a3,.L108
	lw	a2,0(a1)
	lw	a4,12(a1)
	li	t1,8
	add	a6,a2,a5
	lbu	s3,0(a6)
	addi	a7,a4,1
	bext	s3,s3,a4
	beq	a7,t1,.L36
	sw	a7,12(a1)
	lbu	s2,0(a6)
	addi	a0,a4,2
	bext	s2,s2,a7
	bne	a0,t1,.L38
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L107
	add	a4,a2,a5
	lbu	a4,0(a4)
	li	a6,1
.L41:
	sw	a6,12(a1)
.L43:
	slli	a4,a4,1
	andi	a4,a4,2
	or	s2,a4,s2
	bleu	a3,a5,.L91
	lw	a4,12(a1)
	add	a7,a2,a5
	lbu	a0,0(a7)
	li	t4,8
	addi	t3,a4,1
	bext	t1,a0,a4
	beq	t3,t4,.L45
	sw	t3,12(a1)
	lbu	a0,0(a7)
	addi	a6,a4,2
	sra	a0,a0,t3
	bne	a6,t4,.L47
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L91
	add	a7,a2,a5
	lbu	a4,0(a7)
	slli	a0,a0,1
	or	a0,a0,t1
	li	t3,1
.L89:
	sw	t3,12(a1)
	lbu	a6,0(a7)
	slli	a4,a4,2
	andi	a4,a4,4
	addi	t1,t3,1
	li	t4,8
	or	a4,a4,a0
	sra	a0,a6,t3
	bne	t1,t4,.L54
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L91
	slli	a0,a0,3
	or	a4,a0,a4
	add	a0,a2,a5
	lbu	s1,0(a0)
	li	a6,1
.L57:
	sw	a6,12(a1)
.L59:
	slli	s1,s1,4
	andi	s1,s1,16
	or	s1,s1,a4
	addi	s1,s1,257
	bleu	a3,a5,.L93
	lw	a4,12(a1)
	add	a7,a2,a5
	lbu	a0,0(a7)
	li	t4,8
	addi	t3,a4,1
	bext	t1,a0,a4
	beq	t3,t4,.L60
	sw	t3,12(a1)
	lbu	a0,0(a7)
	addi	a6,a4,2
	sra	a0,a0,t3
	bne	a6,t4,.L62
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L93
	add	a7,a2,a5
	lbu	a4,0(a7)
	slli	a0,a0,1
	or	a0,a0,t1
	li	t3,1
.L88:
	sw	t3,12(a1)
	lbu	a6,0(a7)
	slli	a4,a4,2
	andi	a4,a4,4
	addi	t1,t3,1
	li	t4,8
	or	a4,a4,a0
	sra	a0,a6,t3
	bne	t1,t4,.L69
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L93
	slli	a0,a0,3
	or	a4,a0,a4
	add	a0,a2,a5
	lbu	s5,0(a0)
	li	a6,1
.L72:
	sw	a6,12(a1)
.L74:
	slli	s5,s5,4
	andi	s5,s5,16
	or	s5,s5,a4
	addi	s5,s5,1
	bleu	a3,a5,.L95
	lw	a6,12(a1)
	add	a7,a2,a5
	lbu	a4,0(a7)
	li	t3,8
	addi	t1,a6,1
	bext	a4,a4,a6
	beq	t1,t3,.L76
	sw	t1,12(a1)
	lbu	a0,0(a7)
	addi	a6,a6,2
	sra	a0,a0,t1
	bne	a6,t3,.L78
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L95
	lw	a6,12(a1)
	slli	a0,a0,1
	add	a7,a2,a5
	or	a4,a0,a4
	lbu	a0,0(a7)
	li	t3,8
	addi	t1,a6,1
	sra	a0,a0,a6
	bne	t1,t3,.L109
.L82:
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L95
	slli	a0,a0,2
	add	a7,a2,a5
	lw	a2,12(a1)
	or	a3,a0,a4
	lbu	a4,0(a7)
	li	a6,8
	addi	a0,a2,1
	sra	a4,a4,a2
	bne	a0,a6,.L110
.L84:
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	j	.L85
.L36:
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L107
	add	a6,a2,a5
	lbu	s2,0(a6)
	li	a0,1
	and	s2,s2,a0
.L38:
	sw	a0,12(a1)
	lbu	a4,0(a6)
	li	a7,8
	addi	a6,a0,1
	sra	a4,a4,a0
	bne	a6,a7,.L41
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	j	.L43
.L45:
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L91
	add	a7,a2,a5
	lbu	a0,0(a7)
	li	a6,1
.L47:
	sw	a6,12(a1)
	lbu	a4,0(a7)
	slli	a0,a0,1
	andi	a0,a0,2
	addi	t3,a6,1
	li	t4,8
	or	a0,a0,t1
	sra	a4,a4,a6
	bne	t3,t4,.L89
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L91
	slli	a4,a4,2
	add	a7,a2,a5
	or	a4,a4,a0
	lbu	a0,0(a7)
	li	t1,1
.L54:
	sw	t1,12(a1)
	lbu	s1,0(a7)
	slli	a0,a0,3
	andi	a0,a0,8
	addi	a6,t1,1
	li	a7,8
	sra	s1,s1,t1
	or	a4,a0,a4
	bne	a6,a7,.L57
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	j	.L59
.L60:
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L93
	add	a7,a2,a5
	lbu	a0,0(a7)
	li	a6,1
.L62:
	sw	a6,12(a1)
	lbu	a4,0(a7)
	slli	a0,a0,1
	andi	a0,a0,2
	or	a0,a0,t1
	addi	t3,a6,1
	li	t1,8
	sra	a4,a4,a6
	bne	t3,t1,.L88
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L93
	slli	a4,a4,2
	add	a7,a2,a5
	or	a4,a4,a0
	lbu	a0,0(a7)
	li	t1,1
.L69:
	sw	t1,12(a1)
	lbu	s5,0(a7)
	slli	a0,a0,3
	andi	a0,a0,8
	addi	a6,t1,1
	li	a7,8
	sra	s5,s5,t1
	or	a4,a0,a4
	bne	a6,a7,.L72
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	j	.L74
.L76:
	addi	a5,a5,1
	sw	a5,8(a1)
	sw	zero,12(a1)
	bleu	a3,a5,.L95
	add	a7,a2,a5
	lbu	a0,0(a7)
	li	a6,1
.L78:
	sw	a6,12(a1)
	slli	a0,a0,1
	lw	a6,12(a1)
	andi	a0,a0,2
	or	a4,a0,a4
	lbu	a0,0(a7)
	li	t3,8
	addi	t1,a6,1
	sra	a0,a0,a6
	beq	t1,t3,.L82
.L109:
	sw	t1,12(a1)
	slli	a0,a0,2
	lw	a2,12(a1)
	andi	a0,a0,4
	or	a3,a0,a4
	lbu	a4,0(a7)
	li	a6,8
	addi	a0,a2,1
	sra	a4,a4,a2
	beq	a0,a6,.L84
.L110:
	sw	a0,12(a1)
.L85:
	slli	s0,a4,3
	andi	s0,s0,8
	or	s0,s0,a3
	addi	s0,s0,4
.L48:
	lui	a0,%hi(.LC2)
	mv	a1,s3
	addi	a0,a0,%lo(.LC2)
	call	printf
	lui	a0,%hi(.LC3)
	mv	a1,s2
	addi	a0,a0,%lo(.LC3)
	call	printf
	li	a5,2
	bne	s2,a5,.L35
	lui	a0,%hi(.LC5)
	mv	a1,s1
	addi	a0,a0,%lo(.LC5)
	call	printf
	lui	a0,%hi(.LC6)
	mv	a1,s5
	addi	a0,a0,%lo(.LC6)
	call	printf
	lui	a0,%hi(.LC7)
	mv	a1,s0
	addi	a0,a0,%lo(.LC7)
	call	printf
.L87:
	sw	s0,16(s4)
	lw	ra,28(sp)
	lw	s0,24(sp)
	sw	s3,0(s4)
	sw	s2,4(s4)
	sw	s1,8(s4)
	sw	s5,12(s4)
	lw	s1,20(sp)
	lw	s2,16(sp)
	lw	s3,12(sp)
	lw	s5,4(sp)
	mv	a0,s4
	lw	s4,8(sp)
	addi	sp,sp,32
	jr	ra
.L108:
	lui	a0,%hi(.LC2)
	li	a1,-1
	addi	a0,a0,%lo(.LC2)
	call	printf
	lui	a0,%hi(.LC3)
	addi	a0,a0,%lo(.LC3)
	li	a1,-1
	li	s2,-1
	call	printf
	mv	s3,s2
	li	s5,0
	li	s1,256
	li	s0,3
.L35:
	lui	a0,%hi(.LC4)
	mv	a1,s2
	addi	a0,a0,%lo(.LC4)
	call	printf
	j	.L87
.L93:
	li	s5,0
	li	s0,3
	j	.L48
.L91:
	li	s5,0
	li	s1,256
	li	s0,3
	j	.L48
.L95:
	li	s0,3
	j	.L48
.L107:
	lui	a0,%hi(.LC2)
	mv	a1,s3
	addi	a0,a0,%lo(.LC2)
	call	printf
	lui	a0,%hi(.LC3)
	addi	a0,a0,%lo(.LC3)
	li	a1,-1
	call	printf
	li	s5,0
	li	s1,256
	li	s2,-1
	li	s0,3
	j	.L35
	.size	read_deflate_block_header, .-read_deflate_block_header
	.align	2
	.globl	read_code_length_code_lengths
	.type	read_code_length_code_lengths, @function
read_code_length_code_lengths:
	ble	a2,zero,.L111
	lui	a6,%hi(.LANCHOR0)
	addi	a6,a6,%lo(.LANCHOR0)
	sh2add	t4,a2,a6
	li	t3,8
.L113:
	lw	a3,8(a0)
	lw	t0,4(a0)
	bgeu	a3,t0,.L114
	lw	a4,0(a0)
	lw	t5,12(a0)
	add	a7,a4,a3
	addi	a2,t5,1
	lbu	t1,0(a7)
	beq	a2,t3,.L122
	sw	a2,12(a0)
	addi	t6,t5,2
	lbu	a5,0(a7)
	bne	t6,t3,.L116
	addi	a3,a3,1
	sw	a3,8(a0)
	sw	zero,12(a0)
	bleu	t0,a3,.L114
	add	a3,a4,a3
	srai	a4,a5,7
	lbu	a5,0(a3)
	slli	a4,a4,1
	bexti	t1,t1,6
	or	a4,t1,a4
	li	a2,1
.L120:
	sw	a2,12(a0)
.L117:
	slli	a5,a5,2
	andi	a5,a5,4
	or	a5,a5,a4
.L118:
	lw	a4,0(a6)
	addi	a6,a6,4
	sh2add	a4,a4,a1
	sw	a5,0(a4)
	bne	a6,t4,.L113
.L111:
	ret
.L122:
	addi	a3,a3,1
	sw	a3,8(a0)
	sw	zero,12(a0)
	bleu	t0,a3,.L114
	add	a7,a4,a3
	lbu	a5,0(a7)
	li	t6,1
	li	a2,0
.L116:
	sw	t6,12(a0)
	sra	a4,a5,a2
	lbu	a5,0(a7)
	slli	a4,a4,1
	andi	a4,a4,2
	bext	t1,t1,t5
	addi	a2,a2,2
	sra	a5,a5,t6
	or	a4,a4,t1
	bne	a2,t3,.L120
	addi	a3,a3,1
	sw	a3,8(a0)
	sw	zero,12(a0)
	j	.L117
.L114:
	li	a5,-1
	j	.L118
	.size	read_code_length_code_lengths, .-read_code_length_code_lengths
	.align	2
	.globl	reverse_bits
	.type	reverse_bits, @function
reverse_bits:
	mv	a3,a0
	beq	a1,zero,.L126
	addi	a1,a1,-1
	mv	a4,a1
	li	a0,0
	li	a2,-1
.L125:
	sub	a5,a1,a4
	bext	a5,a3,a5
	sll	a5,a5,a4
	or	a0,a0,a5
	addi	a4,a4,-1
	zext.h	a0,a0
	bne	a4,a2,.L125
	ret
.L126:
	li	a0,0
	ret
	.size	reverse_bits, .-reverse_bits
	.align	2
	.globl	canonical_huffman_codes
	.type	canonical_huffman_codes, @function
canonical_huffman_codes:
	addi	sp,sp,-144
	sw	s0,136(sp)
	sw	s1,132(sp)
	sw	s2,128(sp)
	mv	s1,a2
	mv	s2,a0
	mv	s0,a1
	mv	a0,sp
	li	a2,64
	li	a1,0
	sw	ra,140(sp)
	call	memset
	ble	s1,zero,.L129
	mv	a6,a0
	mv	a5,s0
	sh2add	a2,s1,s0
.L131:
	lw	a4,0(a5)
	addi	a5,a5,4
	sh2add	a3,a4,a6
	ble	a4,zero,.L130
	lw	a4,0(a3)
	addi	a4,a4,1
	sw	a4,0(a3)
.L130:
	bne	a5,a2,.L131
.L129:
	li	a2,64
	li	a1,0
	addi	a0,sp,64
	call	memset
	lw	a2,0(sp)
	lw	a3,4(sp)
	lw	a4,8(sp)
	slli	a2,a2,1
	add	a3,a2,a3
	slli	a3,a3,1
	lw	a5,12(sp)
	add	a4,a3,a4
	slli	a4,a4,1
	lw	t3,16(sp)
	add	a5,a4,a5
	slli	a5,a5,1
	lw	t1,20(sp)
	add	t3,a5,t3
	slli	t3,t3,1
	lw	a7,24(sp)
	add	t1,t3,t1
	slli	t1,t1,1
	lw	a6,28(sp)
	add	a7,t1,a7
	slli	a7,a7,1
	mv	t6,a0
	lw	a0,32(sp)
	add	a6,a7,a6
	slli	a6,a6,1
	lw	a1,36(sp)
	add	a0,a6,a0
	slli	a0,a0,1
	sw	a2,68(sp)
	lw	a2,40(sp)
	add	a1,a0,a1
	slli	a1,a1,1
	sw	a3,72(sp)
	lw	a3,44(sp)
	add	a2,a1,a2
	slli	a2,a2,1
	sw	a4,76(sp)
	lw	a4,48(sp)
	add	a3,a2,a3
	slli	a3,a3,1
	sw	a5,80(sp)
	lw	a5,52(sp)
	add	a4,a3,a4
	slli	a4,a4,1
	sw	t3,84(sp)
	lw	t3,56(sp)
	add	a5,a4,a5
	slli	a5,a5,1
	sw	a7,92(sp)
	add	a7,a5,t3
	slli	a7,a7,1
	sw	t1,88(sp)
	sw	a6,96(sp)
	sw	a0,100(sp)
	sw	a1,104(sp)
	sw	a2,108(sp)
	sw	a3,112(sp)
	sw	a4,116(sp)
	sw	a5,120(sp)
	sw	a7,124(sp)
	ble	s1,zero,.L128
	mv	a0,s2
	sh2add	t5,s1,s2
	mv	a1,s0
	j	.L137
.L133:
	sh	zero,0(a0)
	sb	zero,2(a0)
	addi	a0,a0,4
	addi	a1,a1,4
	beq	a0,t5,.L128
.L137:
	lw	a6,0(a1)
	ble	a6,zero,.L133
	sh2add	a5,a6,t6
	andi	a7,a6,0xff
	lw	t4,0(a5)
	beq	a7,zero,.L138
	andi	t1,a6,255
	addi	t1,t1,-1
	zext.h	t3,t4
	li	a5,0
	li	a3,0
.L135:
	sub	a2,t1,a5
	bext	a4,t3,a5
	addi	a5,a5,1
	sll	a4,a4,a2
	andi	a2,a5,0xff
	or	a3,a3,a4
	bgtu	a7,a2,.L135
	sh2add	a6,a6,t6
	addi	t4,t4,1
	sw	t4,0(a6)
	sh	a3,0(a0)
	sb	a7,2(a0)
.L143:
	addi	a0,a0,4
	addi	a1,a1,4
	bne	a0,t5,.L137
.L128:
	lw	ra,140(sp)
	lw	s0,136(sp)
	lw	s1,132(sp)
	lw	s2,128(sp)
	addi	sp,sp,144
	jr	ra
.L138:
	li	a3,0
	sh2add	a6,a6,t6
	addi	t4,t4,1
	sw	t4,0(a6)
	sh	a3,0(a0)
	sb	a7,2(a0)
	j	.L143
	.size	canonical_huffman_codes, .-canonical_huffman_codes
	.align	2
	.globl	huffman_decode_symbol
	.type	huffman_decode_symbol, @function
huffman_decode_symbol:
	lw	t3,4(a0)
	lw	t1,8(a0)
	li	a6,1
	li	a7,0
	li	t4,8
	li	t5,16
.L152:
	bleu	t3,t1,.L145
	lw	a5,0(a0)
	lw	a4,12(a0)
	add	a5,a5,t1
	lbu	a5,0(a5)
	addi	a3,a4,1
	bext	a5,a5,a4
	beq	a3,t4,.L146
	sw	a3,12(a0)
.L147:
	addi	a4,a6,-1
	sll	a5,a5,a4
	or	a7,a7,a5
	zext.h	a7,a7
	ble	a2,zero,.L148
	mv	a5,a1
	li	a4,0
	j	.L151
.L149:
	addi	a4,a4,1
	addi	a5,a5,4
	beq	a2,a4,.L148
.L151:
	lbu	a3,2(a5)
	bne	a3,a6,.L149
	lhu	a3,0(a5)
	bne	a3,a7,.L149
	mv	a0,a4
	ret
.L148:
	addi	a6,a6,1
	bne	a6,t5,.L152
.L145:
	li	a4,-1
	mv	a0,a4
	ret
.L146:
	addi	t1,t1,1
	sw	t1,8(a0)
	sw	zero,12(a0)
	j	.L147
	.size	huffman_decode_symbol, .-huffman_decode_symbol
	.section	.rodata.str1.4
	.align	2
.LC8:
	.string	"Error decoding symbol for literal/length code lengths."
	.align	2
.LC9:
	.string	"Error: Repeat code 16 cannot be the first code length."
	.text
	.align	2
	.globl	read_literal_distance_lengths
	.type	read_literal_distance_lengths, @function
read_literal_distance_lengths:
	ble	a3,zero,.L231
	addi	sp,sp,-64
	sw	s0,56(sp)
	sw	s1,52(sp)
	sw	s2,48(sp)
	sw	s3,44(sp)
	sw	s4,40(sp)
	sw	s5,36(sp)
	sw	s6,32(sp)
	sw	s7,28(sp)
	sw	s8,24(sp)
	sw	ra,60(sp)
	mv	s6,a3
	mv	s1,a0
	mv	s4,a1
	mv	s8,a2
	li	s2,0
	li	s3,8
	li	s0,19
	li	s5,16
	li	s7,15
.L156:
	lw	a3,4(s1)
	lw	a6,8(s1)
	li	a0,0
	li	a1,1
.L164:
	bleu	a3,a6,.L158
	lw	a7,0(s1)
	lw	a4,12(s1)
	add	a5,a7,a6
	lbu	a5,0(a5)
	addi	a2,a4,1
	bext	a5,a5,a4
	beq	a2,s3,.L159
	sw	a2,12(s1)
.L160:
	addi	a4,a1,-1
	sll	a5,a5,a4
	or	a0,a0,a5
	zext.h	a0,a0
	mv	a5,s4
	li	a4,0
	j	.L163
.L161:
	addi	a4,a4,1
	addi	a5,a5,4
	beq	a4,s0,.L232
.L163:
	lbu	a2,2(a5)
	bne	a2,a1,.L161
	lhu	a2,0(a5)
	bne	a2,a0,.L161
	bgt	a4,s7,.L233
	sh2add	a5,s2,s8
	sw	a4,0(a5)
.L167:
	addi	s2,s2,1
	bgt	s6,s2,.L156
	lw	ra,60(sp)
	lw	s0,56(sp)
	lw	s1,52(sp)
	lw	s2,48(sp)
	lw	s3,44(sp)
	lw	s4,40(sp)
	lw	s5,36(sp)
	lw	s6,32(sp)
	lw	s7,28(sp)
	lw	s8,24(sp)
	addi	sp,sp,64
	jr	ra
.L232:
	addi	a1,a1,1
	bne	a1,s5,.L164
.L158:
	lui	a0,%hi(.LC8)
	addi	a0,a0,%lo(.LC8)
.L230:
	lw	s0,56(sp)
	lw	ra,60(sp)
	lw	s1,52(sp)
	lw	s2,48(sp)
	lw	s3,44(sp)
	lw	s4,40(sp)
	lw	s5,36(sp)
	lw	s6,32(sp)
	lw	s7,28(sp)
	lw	s8,24(sp)
	addi	sp,sp,64
	tail	puts
.L159:
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	j	.L160
.L233:
	beq	a4,s5,.L234
	sw	s9,20(sp)
	li	a5,17
	beq	a4,a5,.L235
	bleu	a3,a6,.L185
	lw	t5,12(s1)
	add	a2,a7,a6
	li	a0,8
	addi	a5,t5,1
	lbu	t0,0(a2)
	beq	a5,a0,.L236
	sw	a5,12(s1)
	addi	t1,t5,2
	lbu	s9,0(a2)
	beq	t1,a0,.L237
	sw	t1,12(s1)
	addi	a4,t5,3
	lbu	t2,0(a2)
	beq	a4,a0,.L206
	sw	a4,12(s1)
	addi	a1,t5,4
	lbu	t6,0(a2)
	bne	a1,a0,.L238
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L185
	add	a3,a7,a6
	li	a0,1
	lbu	t3,0(a3)
	li	a2,2
	sw	a0,12(s1)
	lbu	t4,0(a3)
	sw	a2,12(s1)
	lbu	a3,0(a3)
	li	a1,0
	li	t1,6
	srai	a3,a3,2
	li	a2,3
.L191:
	sw	a2,12(s1)
.L200:
	sra	a2,s9,a5
	slli	a2,a2,1
	sra	a6,t2,t1
	sra	a5,t6,a4
	andi	a2,a2,2
	slli	a6,a6,2
	bext	t0,t0,t5
	slli	a5,a5,3
	sra	a4,t3,a1
	andi	a6,a6,4
	or	a2,a2,t0
	andi	a1,a5,8
	or	a2,a2,a6
	slli	a4,a4,4
	sra	a5,t4,a0
	or	a2,a2,a1
	andi	a4,a4,16
	slli	a5,a5,5
	andi	a5,a5,32
	or	a2,a2,a4
	slli	a3,a3,6
	or	a2,a2,a5
	andi	a5,a3,64
	or	a2,a2,a5
	addi	s9,a2,10
	addi	a2,a2,11
	j	.L188
.L234:
	beq	s2,zero,.L169
	bleu	a3,a6,.L172
	lw	a2,12(s1)
	add	a4,a7,a6
	lbu	a5,0(a4)
	addi	a1,a2,1
	sw	a1,12(s1)
	li	a0,8
	beq	a1,a0,.L239
	lbu	a4,0(a4)
	addi	a3,a2,2
	sra	a4,a4,a1
	bne	a3,a0,.L229
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	j	.L194
.L239:
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L172
	add	a6,a7,a6
	lbu	a4,0(a6)
	li	a3,1
.L229:
	sw	a3,12(s1)
.L194:
	sh2add	a3,s2,s8
	bext	a5,a5,a2
	slli	a4,a4,1
	lw	a2,-4(a3)
	andi	a4,a4,2
	or	a5,a5,a4
	addi	a5,a5,3
	sw	a2,0(a3)
	sw	a2,4(a3)
	sw	a2,8(a3)
	li	a4,3
	beq	a5,a4,.L240
	sw	a2,12(a3)
	li	a1,4
	beq	a5,a1,.L176
	sw	a2,16(a3)
	li	a0,6
	mv	a4,a1
	bne	a5,a0,.L176
	sw	a2,20(a3)
	li	a4,5
.L176:
	add	s2,s2,a4
	j	.L167
.L235:
	bleu	a3,a6,.L179
	lw	a1,12(s1)
	add	a4,a7,a6
	li	a2,8
	addi	a5,a1,1
	lbu	a0,0(a4)
	beq	a5,a2,.L241
	sw	a5,12(s1)
	addi	t1,a1,2
	lbu	t3,0(a4)
	sw	t1,12(s1)
	beq	t1,a2,.L242
	lbu	a4,0(a4)
	addi	a3,a1,3
	sra	a4,a4,t1
	bne	a3,a2,.L183
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	li	a5,6
.L196:
	sra	a2,t3,a5
	slli	a2,a2,1
	andi	a2,a2,2
	bext	a0,a0,a1
	slli	a5,a4,2
	or	a2,a2,a0
	andi	a5,a5,4
	or	a2,a2,a5
	addi	s9,a2,2
	addi	a2,a2,3
.L188:
	sh2add	a0,s2,s8
	slli	a2,a2,2
	li	a1,0
	call	memset
	add	s2,s2,s9
	lw	s9,20(sp)
	j	.L167
.L242:
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L179
	li	a5,1
	add	a6,a7,a6
	lbu	a4,0(a6)
	sw	a5,12(s1)
	li	a5,7
	j	.L196
.L237:
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L185
	sw	s10,16(sp)
	add	a2,a7,a6
	li	a4,1
	lbu	t2,0(a2)
	li	a1,2
	sw	a4,12(s1)
	lbu	t6,0(a2)
	li	a0,3
	sw	a1,12(s1)
	li	a5,4
	lbu	t3,0(a2)
	sw	a0,12(s1)
	lbu	t4,0(a2)
	mv	s10,a5
	sw	a5,12(s1)
	li	t1,0
	li	a5,7
.L190:
	lbu	a3,0(a2)
	li	a7,8
	addi	a2,s10,1
	sra	a3,a3,s10
	bne	a2,a7,.L243
	addi	a6,a6,1
	lw	s10,16(sp)
	sw	a6,8(s1)
	sw	zero,12(s1)
	j	.L200
.L241:
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L179
	add	a6,a7,a6
	li	a5,1
	lbu	t3,0(a6)
	sw	a5,12(s1)
	lbu	a4,0(a6)
	li	a5,0
	li	a3,2
	srai	a4,a4,1
.L183:
	sw	a3,12(s1)
	j	.L196
.L240:
	li	a4,2
	add	s2,s2,a4
	j	.L167
.L206:
	addi	a5,a6,1
	sw	a5,8(s1)
	sw	zero,12(s1)
	bleu	a3,a5,.L185
	add	a5,a7,a5
	li	a1,1
	lbu	t6,0(a5)
	li	a0,2
	sw	a1,12(s1)
	lbu	t3,0(a5)
	li	a4,3
	sw	a0,12(s1)
	lbu	t4,0(a5)
	sw	a4,12(s1)
	lbu	a3,0(a5)
	li	a4,0
	li	t1,7
	srai	a3,a3,3
	li	a5,6
	li	a2,4
	j	.L191
.L236:
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L185
	sw	s10,16(sp)
	sw	s11,12(sp)
	add	a2,a7,a6
	li	t1,1
	lbu	s9,0(a2)
	li	a4,2
	sw	t1,12(s1)
	lbu	t2,0(a2)
	li	a1,3
	sw	a4,12(s1)
	lbu	t6,0(a2)
	sw	a1,12(s1)
	lbu	t3,0(a2)
	li	a0,4
	li	a5,0
.L189:
	sw	a0,12(s1)
	addi	s10,a1,2
	li	s11,8
	lbu	t4,0(a2)
	bne	s10,s11,.L244
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L245
	add	a6,a7,a6
	li	a2,1
	lbu	a3,0(a6)
	lw	s10,16(sp)
	lw	s11,12(sp)
	sw	a2,12(s1)
	li	a1,6
	j	.L200
.L169:
	lui	a0,%hi(.LC9)
	addi	a0,a0,%lo(.LC9)
	j	.L230
.L231:
	ret
.L245:
	lw	s10,16(sp)
	lw	s11,12(sp)
.L185:
	li	a2,10
	li	s9,9
	j	.L188
.L179:
	li	a2,2
	li	s9,1
	j	.L188
.L172:
	sh2add	a5,s2,s8
	lw	a4,-4(a5)
	sw	a4,0(a5)
	sw	a4,4(a5)
	li	a4,1
	add	s2,s2,a4
	j	.L167
.L244:
	lw	s11,12(sp)
	sw	s10,12(s1)
	j	.L190
.L243:
	lw	s10,16(sp)
	j	.L191
.L238:
	sw	a1,12(s1)
	addi	a0,t5,5
	li	t4,8
	lbu	t3,0(a2)
	bne	a0,t4,.L246
	addi	a6,a6,1
	sw	a6,8(s1)
	sw	zero,12(s1)
	bleu	a3,a6,.L185
	add	a6,a7,a6
	li	a4,1
	lbu	t4,0(a6)
	sw	a4,12(s1)
	lbu	a3,0(a6)
	li	a0,0
	li	a4,6
	srai	a3,a3,1
	li	a2,2
	j	.L191
.L246:
	sw	s10,16(sp)
	sw	s11,12(sp)
	j	.L189
	.size	read_literal_distance_lengths, .-read_literal_distance_lengths
	.align	2
	.globl	parse_deflate
	.type	parse_deflate, @function
parse_deflate:
	addi	sp,sp,-368
	sw	ra,364(sp)
	sw	s0,360(sp)
	sw	s1,356(sp)
	addi	s0,sp,368
	sw	s2,352(sp)
	sw	s3,348(sp)
	sw	s4,344(sp)
	sw	s5,340(sp)
	sw	s6,336(sp)
	sw	s7,332(sp)
	sw	a0,-364(s0)
	sw	a1,-360(s0)
	addi	a0,s0,-348
	addi	a1,s0,-364
	sw	zero,-356(s0)
	sw	zero,-352(s0)
	addi	s5,s0,-200
	call	read_deflate_block_header
	mv	a0,s5
	li	a2,76
	li	a1,0
	lw	s7,-364(s0)
	lw	s6,-360(s0)
	lw	s3,-356(s0)
	lw	s4,-352(s0)
	lw	s1,-340(s0)
	lw	s2,-336(s0)
	call	memset
	lw	a0,-332(s0)
	ble	a0,zero,.L249
	lui	a6,%hi(.LANCHOR0)
	addi	a6,a6,%lo(.LANCHOR0)
	mv	a2,a6
	li	a3,0
	li	a1,8
.L265:
	bleu	s6,s3,.L252
	add	a5,s7,s3
	lbu	a5,0(a5)
	addi	a4,s4,1
	bext	a7,a5,s4
	beq	a4,a1,.L278
	addi	t1,s4,2
	sra	a4,a5,a4
	bne	t1,a1,.L256
	addi	s3,s3,1
	bleu	s6,s3,.L269
	add	a5,s7,s3
	slli	a4,a4,1
	lbu	a5,0(a5)
	andi	a4,a4,2
	or	a7,a4,a7
	li	s4,1
.L255:
	slli	a5,a5,2
	andi	a5,a5,4
	or	a5,a5,a7
.L254:
	lw	a4,0(a2)
	addi	a3,a3,1
	sh2add	a4,a4,s5
	sw	a5,0(a4)
	beq	a0,a3,.L249
	addi	a2,a2,4
	j	.L265
.L278:
	addi	s3,s3,1
	bleu	s6,s3,.L269
	add	a5,s7,s3
	lbu	a5,0(a5)
	li	s4,2
	slli	a4,a5,1
	and	a4,a4,s4
	or	a7,a4,a7
	srai	a5,a5,1
	j	.L255
.L256:
	slli	a4,a4,1
	andi	a4,a4,2
	addi	s4,s4,3
	or	a7,a4,a7
	sra	a5,a5,t1
	bne	s4,a1,.L255
	addi	s3,s3,1
	li	s4,0
	j	.L255
.L252:
	lw	a5,0(a2)
	li	a4,-1
	addi	a3,a3,1
	sh2add	a5,a5,s5
	sw	a4,0(a5)
	sh2add	a6,a3,a6
	beq	a0,a3,.L249
.L250:
	lw	a5,0(a6)
	addi	a3,a3,1
	addi	a6,a6,4
	sh2add	a5,a5,s5
	sw	a4,0(a5)
	bgt	a0,a3,.L250
.L249:
	addi	s6,s0,-124
	li	a2,76
	li	a1,0
	mv	a0,s6
	call	memset
	addi	a0,s0,-328
	li	a2,64
	li	a1,0
	call	memset
	mv	a6,a0
	mv	a5,s5
.L258:
	lw	a4,0(a5)
	addi	a5,a5,4
	sh2add	a3,a4,a6
	ble	a4,zero,.L257
	lw	a4,0(a3)
	addi	a4,a4,1
	sw	a4,0(a3)
.L257:
	bne	s6,a5,.L258
	lw	a0,-328(s0)
	lw	a1,-324(s0)
	lw	a2,-320(s0)
	slli	a0,a0,1
	add	a1,a0,a1
	slli	a1,a1,1
	lw	a3,-316(s0)
	add	a2,a1,a2
	slli	a2,a2,1
	lw	a4,-312(s0)
	add	a3,a2,a3
	slli	a3,a3,1
	lw	a5,-308(s0)
	add	a4,a3,a4
	slli	a4,a4,1
	lw	a7,-304(s0)
	add	a5,a4,a5
	slli	a5,a5,1
	lw	a6,-300(s0)
	add	a7,a5,a7
	slli	a7,a7,1
	sw	a0,-260(s0)
	lw	a0,-296(s0)
	add	a6,a7,a6
	slli	a6,a6,1
	sw	a1,-256(s0)
	lw	a1,-292(s0)
	add	a0,a6,a0
	slli	a0,a0,1
	sw	a2,-252(s0)
	lw	a2,-288(s0)
	add	a1,a0,a1
	slli	a1,a1,1
	sw	a3,-248(s0)
	lw	a3,-284(s0)
	add	a2,a1,a2
	slli	a2,a2,1
	sw	a4,-244(s0)
	lw	a4,-280(s0)
	add	a3,a2,a3
	slli	a3,a3,1
	sw	a5,-240(s0)
	lw	a5,-276(s0)
	add	a4,a3,a4
	slli	a4,a4,1
	sw	a7,-236(s0)
	lw	a7,-272(s0)
	add	a5,a4,a5
	slli	a5,a5,1
	sw	a0,-228(s0)
	add	a0,a5,a7
	slli	a0,a0,1
	sw	a1,-224(s0)
	sw	zero,-264(s0)
	sw	a6,-232(s0)
	sw	a2,-220(s0)
	sw	a3,-216(s0)
	sw	a4,-212(s0)
	sw	a5,-208(s0)
	sw	a0,-204(s0)
	mv	a1,s6
	addi	t4,s0,-264
	j	.L263
.L259:
	sh	zero,0(a1)
	sb	zero,2(a1)
	addi	a5,s0,-48
	addi	a1,a1,4
	addi	s5,s5,4
	beq	a1,a5,.L279
.L263:
	lw	a0,0(s5)
	ble	a0,zero,.L259
	sh2add	a5,a0,t4
	andi	a6,a0,0xff
	lw	t3,0(a5)
	beq	a6,zero,.L270
	andi	a7,a0,255
	addi	a7,a7,-1
	zext.h	t1,t3
	li	a5,0
	li	a3,0
.L261:
	sub	a2,a7,a5
	bext	a4,t1,a5
	addi	a5,a5,1
	sll	a4,a4,a2
	andi	a2,a5,0xff
	or	a3,a3,a4
	bgtu	a6,a2,.L261
	sh2add	a0,a0,t4
	addi	t3,t3,1
	sw	t3,0(a0)
	sh	a3,0(a1)
	sb	a6,2(a1)
.L280:
	addi	a1,a1,4
	addi	a5,s0,-48
	addi	s5,s5,4
	bne	a1,a5,.L263
.L279:
	add	s7,s1,s2
	slli	a2,s7,2
	addi	a5,a2,15
	andi	a5,a5,-16
	sub	sp,sp,a5
	mv	a0,sp
	li	a1,0
	call	memset
	mv	a3,s7
	mv	a1,s6
	addi	a0,s0,-364
	mv	a2,sp
	sw	s3,-356(s0)
	sw	s4,-352(s0)
	slli	s3,s1,2
	call	read_literal_distance_lengths
	addi	a5,s3,15
	andi	a5,a5,-16
	mv	s5,sp
	sub	sp,sp,a5
	slli	a5,s2,2
	addi	a5,a5,15
	andi	a5,a5,-16
	mv	a0,sp
	mv	a2,s1
	sub	sp,sp,a5
	mv	a1,s5
	call	canonical_huffman_codes
	add	a1,s5,s3
	mv	a2,s2
	mv	a0,sp
	call	canonical_huffman_codes
	addi	sp,s0,-368
	lw	ra,364(sp)
	lw	s0,360(sp)
	lw	s1,356(sp)
	lw	s2,352(sp)
	lw	s3,348(sp)
	lw	s4,344(sp)
	lw	s5,340(sp)
	lw	s6,336(sp)
	lw	s7,332(sp)
	addi	sp,sp,368
	jr	ra
.L270:
	li	a3,0
	sh2add	a0,a0,t4
	addi	t3,t3,1
	sw	t3,0(a0)
	sh	a3,0(a1)
	sb	a6,2(a1)
	j	.L280
.L269:
	li	a5,-1
	li	s4,0
	j	.L254
	.size	parse_deflate, .-parse_deflate
	.section	.rodata.str1.4
	.align	2
.LC10:
	.string	"Width: %u, Height: %u, Bit Depth: %u, Color Type: %u\n"
	.align	2
.LC11:
	.string	"Unsupported PNG format. Only 8-bit depth and RGBA color type are supported."
	.align	2
.LC12:
	.string	"PLTE chunk found\nnot supported"
	.text
	.align	2
	.globl	read_png
	.type	read_png, @function
read_png:
	addi	sp,sp,-80
	sw	s3,60(sp)
	sw	s4,56(sp)
	sw	s7,44(sp)
	sw	ra,76(sp)
	li	s7,8
	sw	a2,8(sp)
	sw	a5,12(sp)
	mv	s4,a3
	mv	s3,a4
	bleu	a1,s7,.L282
	sw	s6,48(sp)
	lui	s6,%hi(.LC12)
	sw	s1,68(sp)
	sw	s2,64(sp)
	sw	s5,52(sp)
	sw	s10,32(sp)
	lui	s5,%hi(.LC10)
	li	s10,1380208640
	li	s1,1163153408
	li	s2,1413562368
	addi	a5,s6,%lo(.LC12)
	sw	s8,40(sp)
	sw	s9,36(sp)
	sw	s0,72(sp)
	sw	s11,28(sp)
	mv	s9,a1
	mv	s8,a0
	addi	s10,s10,-1975
	addi	s1,s1,-944
	addi	s2,s2,1097
	sw	a5,4(sp)
	addi	s5,s5,%lo(.LC10)
	j	.L288
.L283:
	beq	a5,s1,.L293
	beq	a5,s2,.L294
.L285:
	add	s0,s7,s0
	addi	s7,s0,12
	bleu	s9,s7,.L295
.L288:
	add	a5,s8,s7
	lbu	a1,1(a5)
	lbu	a2,5(a5)
	lbu	a6,0(a5)
	lbu	a3,2(a5)
	lbu	a0,4(a5)
	lbu	a4,6(a5)
	lbu	s0,3(a5)
	lbu	a5,7(a5)
	slli	a1,a1,8
	slli	a2,a2,8
	or	a1,a1,a6
	slli	a3,a3,16
	or	a2,a2,a0
	slli	a4,a4,16
	or	a3,a3,a1
	slli	s0,s0,24
	or	a4,a4,a2
	slli	a5,a5,24
	or	s0,s0,a3
	addi	a1,s7,8
	or	a5,a5,a4
	rev8	s0,s0
	add	a1,s8,a1
	bne	a5,s10,.L283
	lbu	a7,1(a1)
	lbu	a6,5(a1)
	lbu	a4,4(a1)
	lbu	t1,0(a1)
	lbu	a3,2(a1)
	lbu	a0,6(a1)
	lbu	a5,3(a1)
	lbu	a2,7(a1)
	slli	a7,a7,8
	slli	a6,a6,8
	lbu	s11,8(a1)
	lbu	s6,9(a1)
	or	a6,a6,a4
	or	a7,a7,t1
	slli	a3,a3,16
	slli	a0,a0,16
	or	a3,a3,a7
	slli	a1,a5,24
	or	a0,a0,a6
	slli	a2,a2,24
	or	a1,a1,a3
	or	a2,a2,a0
	mv	a3,s11
	rev8	a1,a1
	rev8	a2,a2
	mv	a4,s6
	mv	a0,s5
	call	printf
	li	a5,8
	li	a3,6
	bne	s11,a5,.L284
	beq	s6,a3,.L285
.L284:
	lui	a0,%hi(.LC11)
	addi	a0,a0,%lo(.LC11)
	call	puts
	lw	ra,76(sp)
	lw	s0,72(sp)
	lw	s1,68(sp)
	lw	s2,64(sp)
	lw	s5,52(sp)
	lw	s6,48(sp)
	lw	s8,40(sp)
	lw	s9,36(sp)
	lw	s10,32(sp)
	lw	s11,28(sp)
	lw	s3,60(sp)
	lw	s4,56(sp)
	lw	s7,44(sp)
	li	a0,0
	addi	sp,sp,80
	jr	ra
.L293:
	lw	a0,4(sp)
	add	s0,s7,s0
	addi	s7,s0,12
	call	puts
	bgtu	s9,s7,.L288
.L295:
	lw	s0,72(sp)
	lw	s1,68(sp)
	lw	s2,64(sp)
	lw	s5,52(sp)
	lw	s6,48(sp)
	lw	s8,40(sp)
	lw	s9,36(sp)
	lw	s10,32(sp)
	lw	s11,28(sp)
.L282:
	lbu	a2,1(s4)
	lbu	a1,0(s4)
	lui	a0,%hi(.LC0)
	addi	a0,a0,%lo(.LC0)
	call	printf
	lbu	a4,0(s4)
	li	a5,120
	bne	a4,a5,.L296
	addi	s4,s4,2
.L290:
	lw	a1,0(s3)
	lw	a2,12(sp)
	mv	a0,s4
	addi	a1,a1,-2
	sw	a1,0(s3)
	call	parse_deflate
	lw	ra,76(sp)
	lw	a0,8(sp)
	lw	s3,60(sp)
	lw	s4,56(sp)
	lw	s7,44(sp)
	addi	sp,sp,80
	jr	ra
.L294:
	lw	a0,0(s3)
	mv	a2,s0
	add	a0,s4,a0
	call	memcpy
	lw	a5,0(s3)
	add	a5,a5,s0
	sw	a5,0(s3)
	j	.L285
.L296:
	lui	a0,%hi(.LC1)
	addi	a0,a0,%lo(.LC1)
	call	puts
	j	.L290
	.size	read_png, .-read_png
	.section	.rodata.str1.4
	.align	2
.LC14:
	.string	"rb"
	.align	2
.LC15:
	.string	"file doesn't exist"
	.align	2
.LC16:
	.string	"Valid PNG file. size %ld\n"
	.align	2
.LC17:
	.string	"Invalid PNG file."
	.align	2
.LC13:
	.string	"test_paint.png"
	.section	.text.startup,"ax",@progbits
	.align	2
	.globl	main
	.type	main, @function
main:
	lui	a5,%hi(.LC13)
	addi	a5,a5,%lo(.LC13)
	lw	a6,0(a5)
	lw	a2,4(a5)
	lw	a3,8(a5)
	lhu	a4,12(a5)
	lbu	a5,14(a5)
	addi	sp,sp,-48
	lui	a1,%hi(.LC14)
	addi	a1,a1,%lo(.LC14)
	addi	a0,sp,16
	sw	ra,44(sp)
	sw	s0,40(sp)
	sw	s1,36(sp)
	sw	a6,16(sp)
	sw	a2,20(sp)
	sw	a3,24(sp)
	sh	a4,28(sp)
	sb	a5,30(sp)
	call	fopen
	beq	a0,zero,.L303
	li	a2,2
	li	a1,0
	sw	s2,32(sp)
	mv	s2,a0
	call	fseek
	mv	a0,s2
	call	ftell
	mv	s1,a0
	mv	a0,s2
	call	rewind
	mv	a0,s1
	call	malloc
	mv	a3,s2
	mv	a2,s1
	li	a1,1
	mv	s0,a0
	call	fread
	mv	a0,s2
	call	fclose
	lbu	a4,0(s0)
	li	a5,137
	bne	a4,a5,.L300
	lbu	a4,1(s0)
	li	a5,80
	bne	a4,a5,.L300
	lbu	a4,2(s0)
	li	a5,78
	bne	a4,a5,.L300
	lbu	a4,3(s0)
	li	a5,71
	bne	a4,a5,.L300
	lbu	a4,4(s0)
	li	a5,13
	bne	a4,a5,.L300
	lbu	a5,5(s0)
	li	a4,10
	bne	a5,a4,.L300
	lbu	a3,6(s0)
	li	a4,26
	bne	a3,a4,.L300
	lbu	a4,7(s0)
	bne	a4,a5,.L300
	lui	a0,%hi(.LC16)
	addi	a0,a0,%lo(.LC16)
	mv	a1,s1
	call	printf
	lw	s2,32(sp)
.L299:
	lui	a5,%hi(inflated_data.0)
	lui	a3,%hi(compressed_data.1)
	lui	a2,%hi(pixel_data.2)
	mv	a1,s1
	addi	a4,sp,12
	addi	a5,a5,%lo(inflated_data.0)
	addi	a3,a3,%lo(compressed_data.1)
	addi	a2,a2,%lo(pixel_data.2)
	mv	a0,s0
	sw	zero,12(sp)
	call	read_png
	mv	a0,s0
	call	free
	lw	ra,44(sp)
	lw	s0,40(sp)
	lw	s1,36(sp)
	li	a0,0
	addi	sp,sp,48
	jr	ra
.L300:
	lui	a0,%hi(.LC17)
	addi	a0,a0,%lo(.LC17)
	call	puts
	lw	s2,32(sp)
	j	.L299
.L303:
	lui	a0,%hi(.LC15)
	addi	a0,a0,%lo(.LC15)
	call	printf
	li	s0,0
	j	.L299
	.size	main, .-main
	.section	.rodata
	.align	2
	.set	.LANCHOR0,. + 0
	.type	CODE_LENGTH_ORDER, @object
	.size	CODE_LENGTH_ORDER, 76
CODE_LENGTH_ORDER:
	.word	16
	.word	17
	.word	18
	.word	0
	.word	8
	.word	7
	.word	9
	.word	6
	.word	10
	.word	5
	.word	11
	.word	4
	.word	12
	.word	3
	.word	13
	.word	2
	.word	14
	.word	1
	.word	15
	.bss
	.align	2
	.type	inflated_data.0, @object
	.size	inflated_data.0, 1048576
inflated_data.0:
	.zero	1048576
	.type	compressed_data.1, @object
	.size	compressed_data.1, 1048576
compressed_data.1:
	.zero	1048576
	.type	pixel_data.2, @object
	.size	pixel_data.2, 1048576
pixel_data.2:
	.zero	1048576
	.ident	"GCC: (g6afcc4f6d) 16.1.0"
	.section	.note.GNU-stack,"",@progbits
