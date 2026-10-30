/* Layout for the riscv_cpu core (./run_bench.sh TARGET core): one memory
 * from address 0, as in ../linker.ld; the program is loaded from
 * program_hex.txt. */
OUTPUT_ARCH(riscv)
ENTRY(_start)
SECTIONS {
  . = 0;
  .text   : { *(.text.init) *(.text*) }
  .rodata : { *(.rodata*) *(.srodata*) }
  .data   : { *(.data*) *(.sdata*) }
  .bss    : { __bss_start = .; *(.sbss*) *(.bss*) *(COMMON) __bss_end = .; }
  . = ALIGN(16);
  _heap_start = .;
}
