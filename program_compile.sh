#!/bin/bash
cd ../riscv_coding
riscv64-unknown-elf-gcc -march="rv32i$2" -mabi=ilp32 -ffreestanding -O3 -c $1.c -o $1.o
riscv64-unknown-elf-as -march="rv32i$2" -mabi=ilp32 start.s -o start.o
riscv64-unknown-elf-ld -m elf32lriscv -T linker.ld start.o $1.o -o $1.elf
riscv64-unknown-elf-objcopy -O binary $1.elf $1.bin
python3 -c "d=open('$1.bin','rb').read(); print('\n'.join(d[i:i+4][::-1].hex() for i in range(0,len(d),4)))" > program_hex.txt
mv program_hex.txt ../riscv_cpu/program_hex.txt
