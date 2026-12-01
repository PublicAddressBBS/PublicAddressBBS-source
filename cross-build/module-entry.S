    .section .text.entry,"ax"
    .globl pa_entry
pa_entry:
    /* Public Address passes one pointer and expects the callee to pop it. */
    move.l 4(%sp),-(%sp)
    bsr.w pa_module_main
    addq.l #4,%sp
    move.l (%sp)+,%a0
    addq.l #4,%sp
    jmp (%a0)

    .text
    .globl pa_pause_prompt
pa_pause_prompt:
    move.l 8(%sp),%a0
    move.l 132(%a0),%a0
    move.l 4(%sp),-(%sp)
    jsr (%a0)
    rts

    .globl pa_pop_module
pa_pop_module:
    move.l 4(%sp),%a0
    move.l 588(%a0),%a0
    jmp (%a0)
