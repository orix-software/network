    ; return A=0 if it's  a host
    ; Return A=1 if it's an IP
    ; return A=2 if it's invalid : todo

    ; Is a host
    ; www.oric.org
    ; www.oric.

.proc is_a_host
    ; A & Y a ptr
    sta     RES
    sty     RES+1
    ldy     #$00
    lda     (RES),y
    cmp     #'A'
    bcs     isHost
    lda     #$01
    rts

isHost:
    lda     #$00
    rts
.endproc
