OUTPUT_ARCH(riscv)
ENTRY(_start)
MEMORY { RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 16M }
SECTIONS {
  .text   : { *(.text.init) *(.text*) } > RAM
  .rodata : { *(.rodata*) *(.srodata*) } > RAM
  .data   : { *(.data*) *(.sdata*) } > RAM
  .bss    : { __bss_start = .; *(.sbss*) *(.bss*) *(COMMON) __bss_end = .; } > RAM
  . = ALIGN(16);
  _heap_start = .;
  _stack_top = ORIGIN(RAM) + LENGTH(RAM);
}