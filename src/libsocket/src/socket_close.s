; X contains the id of the socket

SOCKET_CLOSE_DEBUG=1

.proc socket_close
    lda     #$00
    sta     socket_state,x

.ifdef SOCKET_CLOSE_DEBUG
    print str_closing_socket
    txa
    ldy     #$00
    ldx     #$20 ;
    stx     DEFAFF
    ldx     #$00
    BRK_KERNEL XDECIM
    crlf
.endif

    ; Close socket
    txa
    lda     #CH395_SOCKET0
    jsr     _ch395_close_socket_sn

    rts
.endproc

.ifdef SOCKET_CLOSE_DEBUG
str_closing_socket:
    .asciiz "Closing socket ... "
.endif

