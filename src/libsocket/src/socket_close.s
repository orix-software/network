; X contains the id of the socket

SOCKET_CLOSE_DEBUG=1

.proc socket_close
    lda     #$00
    sta     socket_state,x

.ifdef SOCKET_CLOSE_DEBUG
    ; save socket id
    txa
    pha
    print str_closing_socket
    txa
    ldy     #$00
    ldx     #$20 ;
    stx     DEFAFF
    ldx     #$00
    BRK_KERNEL XDECIM
    crlf
    pla
    tax
.endif

    ; Close socket
    txa
    jsr     _ch395_close_socket_sn

    rts
.endproc

.ifdef SOCKET_CLOSE_DEBUG
str_closing_socket:
    .byte "[libsocket/socket_close.s] Closing socket ... ",$00
.endif

