ENTRY(pa_entry)
SECTIONS
{
  .text 0 : {
    KEEP(*(.text.entry))
    *(.text .text.* .rodata .rodata.*)
    *(.data.n_.Ld*)
  }
  /DISCARD/ : { *(.note.GNU-stack .comment) }
}
