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
    sta     socket_protocol,x


    lda     tmp_socket ; return the id of the socket
    rts
tmp_socket:
    .res 1
tmp_protocol:
    .res 1
.endproc


socket_state:
    .res NETWORK_MAX_SOCKET

socket_addr_low:
    .byte <socket_0
    .byte <socket_1
    .byte <socket_2
    .byte <socket_3
    .byte <socket_4
    .byte <socket_5
    .byte <socket_6
    .byte <socket_7
socket_addr_high:
    .byte >socket_0
    .byte >socket_1
    .byte >socket_2
    .byte >socket_3
    .byte >socket_4
    .byte >socket_5
    .byte >socket_6
    .byte >socket_7

socket_protocol:
    .res NETWORK_MAX_SOCKET


socket_0:
    .tag _SOCKET
socket_1:
    .tag _SOCKET
socket_2:
    .tag _SOCKET
socket_3:
    .tag _SOCKET
socket_4:
    .tag _SOCKET
socket_5:
    .tag _SOCKET
socket_6:
    .tag _SOCKET
socket_7:
    .tag _SOCKET
