; SOCKET sock = socket(AF_INET, SOCK_STREAM, 0);

; A = 0
; Y SOCK_STREAM
; X : AF_INET (erased and not used)

SOCKET_DEBUG=1

.proc socket
    ; Looking for available socket

.ifdef SOCKET_DEBUG
    sta     debug_save_A
    sty     debug_save_Y
    stx     debug_save_X
    print str_opening_socket
    lda     debug_save_A
    ldy     debug_save_Y
    ldx     debug_save_X
.endif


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


socket_protocol:
    .res NETWORK_MAX_SOCKET

.ifdef SOCKET_DEBUG
str_opening_socket:
    .asciiz "Opening socket ... "
debug_save_A:
    .res 1
debug_save_X:
    .res 1
debug_save_Y:
    .res 1
.endif
