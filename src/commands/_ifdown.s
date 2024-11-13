.import ch395_reset_all

.proc _ifdown
    ldx     #$00

@L1:
    jsr     ch395_reset_all ; Reset the chip, in that case, if chip is in unstable state, we can restart again network
    inx
    cpx     #$02
    bne     @L1
    rts
.endproc
