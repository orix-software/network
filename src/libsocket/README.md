
## Open a socket tcp

    lda     #$00
    ldx     #AF_INET
    ldy     #SOCK_STREAM
    jsr     socket
    ; If A = INVALID_SOCKET, max socket reached else return socket id
    rts

## Open a socket icmp

    lda     #$00
    ldx     #AF_INET
    ldy     #CH395_PROTO_TYPE_IP_RAW
    jsr     socket
    ; If A = INVALID_SOCKET, max socket reached else return socket id
    rts

# Send

    ; X socket
    ; AY ptr
    ; RES size buffer

    jsr     socket_send