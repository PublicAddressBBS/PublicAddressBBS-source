/* Public Address passes one pointer on the Pascal stack. GCC uses the C
 * calling convention internally. Preserve A4 by never using an A4 world. */
__asm__(
    ".text\n"
    ".globl pa_entry\n"
    "pa_entry:\n"
    "move.l (4,%sp), -(%sp)\n"
    "bsr.w .Lshould_beep\n"
    "addq.l #4, %sp\n"
    "tst.l %d0\n"
    "beq.s 1f\n"
    "move.w #1, -(%sp)\n"
    ".short 0xa9c8\n" /* SysBeep */
    "1:\n"
    "move.l (%sp)+, %a0\n"
    "addq.l #4, %sp\n"
    "jmp (%a0)\n");

/* v0.9b9: CompatRef at offset 0, X-message at offset 0x94.
 * Beep on XInitialize and ignore every other message. */
__attribute__((used, noinline))
static int should_beep(const short *globals) __asm__(".Lshould_beep");

static int should_beep(const short *globals)
{
    return globals && globals[0] == 12 && globals[0x94 / 2] == 1;
}
