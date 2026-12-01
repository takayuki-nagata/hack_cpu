OUTPUT_ARCH( "riscv" )
ENTRY( rvtest_entry_point )

SECTIONS
{
  . = 0x80000000;
  .text.init : {
    *(.text.init*)
  }
  .text.rvtest : {
    *(.text.rvtest*)
  }
  .text : {
    *(.text)
  }
  .rodata : {
    *(.rodata*)
  }
  .data : {
    *(.data*)
  }
  .tohost : {
    *(.tohost*)
  }
  .bss : {
    *(.bss*)
  }
  .text.rvmodel : {
    *(.text.rvmodel*)
  }
}
