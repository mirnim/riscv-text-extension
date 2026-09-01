#!/bin/bash
cd ../riscv_cpu
verilator --binary --timing --top-module testbench -f files.f --trace
./obj_dir/Vtestbench
cd ../riscv_coding