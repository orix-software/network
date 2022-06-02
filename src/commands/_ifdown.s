

.proc _ifdown
    jsr     _ch395_reset_all ; Reset the chip, in that case, if chip is in unstable state, we can restart again network
    rts
.endproc
