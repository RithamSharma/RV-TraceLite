ENTRY(_start)
MEMORY { ram (rwx) : ORIGIN = 0, LENGTH = 4K }
SECTIONS {
    .text : { *(.text.start) *(.text*) } > ram
    ASSERT(. <= 0x300, "text overlaps result mailbox")
    . = 0x400;
    .data 0x400 : { *(.rodata*) *(.sdata*) *(.data*) } > ram
    .bss : { *(.sbss*) *(.bss*) *(COMMON) } > ram
    ASSERT(. <= 0x800, "data overlaps stack reserve")
}
