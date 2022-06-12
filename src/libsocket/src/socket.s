; SOCKET sock = socket(AF_INET, SOCK_STREAM, 0);

; A = 0
; Y SOCK_STREAM
; X : AF_INET (erased and not used)

.proc socket
    ; Looking for available socket
    ldx     #$00
@L1:
    lda     socket_state,x
    beq     socketfound
    inx
    cpx     #NETWORK_MAX_SOCKET
    bne     @L1
    ; Error, return INVALID
    lda     #INVALID_SOCKET
    rts

socketfound:
    lda     #AF_INET                ; Store Socket type
    sta     socket_state,x          ;
    ; X contains the id of the socket here
    txa     ; Get the id socket
    sta     tmp_socket
    sty     tmp_protocol
    ldx     tmp_protocol
    jsr     _ch395_set_proto_type_sn

    ldx     tmp_socket
    lda     tmp_protocol
    sta     socket_protocol


    lda     tmp_socket ; return the id of the socket
    rts
tmp_socket:
    .res 1
tmp_protocol:
    .res 1
.endproc


socket_state:
    .res NETWORK_MAX_SOCKET


socket_protocol:
    .res NETWORK_MAX_SOCKET

