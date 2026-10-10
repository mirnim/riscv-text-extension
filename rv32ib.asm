
rv32i_b_bit_benchmark.elf:     file format elf32-littleriscv


Disassembly of section .text:

80000000 <_start>:
80000000:	008000ef          	jal	80000008 <main>
80000004:	0000006f          	j	80000004 <_start+0x4>

80000008 <main>:
80000008:	000f45b7          	lui	a1,0xf4
8000000c:	182a17b7          	lui	a5,0x182a1
80000010:	23f58593          	addi	a1,a1,575 # f423f <_start-0x7ff0bdc1>
80000014:	00878793          	addi	a5,a5,8 # 182a1008 <_start-0x67d5eff8>
80000018:	01000613          	li	a2,16
8000001c:	60279713          	cpop	a4,a5
80000020:	0017e693          	ori	a3,a5,1
80000024:	60169513          	ctz	a0,a3
80000028:	60069693          	clz	a3,a3
8000002c:	fff58593          	addi	a1,a1,-1
80000030:	00c70733          	add	a4,a4,a2
80000034:	00a70733          	add	a4,a4,a0
80000038:	00d70633          	add	a2,a4,a3
8000003c:	00f647b3          	xor	a5,a2,a5
80000040:	00779713          	slli	a4,a5,0x7
80000044:	4197d793          	srai	a5,a5,0x19
80000048:	00f76733          	or	a4,a4,a5
8000004c:	40375793          	srai	a5,a4,0x3
80000050:	40f777b3          	andn	a5,a4,a5
80000054:	fc0594e3          	bnez	a1,8000001c <main+0x14>
80000058:	00f64633          	xor	a2,a2,a5
8000005c:	800017b7          	lui	a5,0x80001
80000060:	06c7a623          	sw	a2,108(a5) # 8000106c <__DATA_BEGIN__>
80000064:	00000513          	li	a0,0
80000068:	00008067          	ret
