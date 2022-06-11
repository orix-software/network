
.proc _videotx
    lda     #$00
    ldx     #AF_INET
    ldy     #SOCK_DGRAM
    jsr     socket

 ;   sta     current_socket
    cmp     #INVALID_SOCKET
    ;bne     @continue

    rts
.endproc
