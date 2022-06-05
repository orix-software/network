; X contains the id of the socket

.proc socket_close
    lda     #$00
    sta     socket_state,x

    ; Close socket
    txa
    lda     #CH395_SOCKET0
    jsr     _ch395_close_socket_sn

    rts
.endproc
