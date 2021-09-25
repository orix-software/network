.export _dig

.proc _dig
    lda     stack_ip_started_flag
    bne     @start

    lda     #<str_no_networking
    ldy     #>str_no_networking
    BRK_KERNEL XWSTR0
    rts

@start:
    jsr     _resolver
    rts
.endproc
