
;debug_socket = 1

.proc socket_open_test
    ; save socket id
    sta     save_socket_id


    ; Waiting status
    ldx     #$00
@waiting_for_socket:
    stx     save_x
    lda     save_socket_id
    jsr     _ch395_get_socket_status_sn

    cmp     #CH395_SOCKET_OPEN
    beq     @continue

    ; open socket
    lda     save_socket_id
    jsr     _ch395_open_socket_sn



@waiting:
    ldx     save_x
    inx
    cpx     #100
    beq     @exit_near
    jmp     @waiting_for_socket
@exit_near:
    lda     #ENOTCONN ; return error
    rts
@socket_used:
    jmp     @exit_near
    rts

@continue:

    ldx     save_socket_id
    lda     socket_protocol,x
    cmp     #SOCK_DGRAM   ; Udp ? yes
    beq     @connected

   ; print   #'T'
    lda     save_socket_id
    jsr     _ch395_tcp_connect_sn

@waiting_for_tcp_connect:
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_tcp_connect
    beq     @connected


; Waiting for connection
    ldy     #$00
    ldx     #$00
@waiting_for_connection:
    stx     save_x


    lda     save_socket_id ; socket 0
    jsr     _ch395_get_int_status_sn
    and     #CH395_SINT_STAT_CONNECT
    cmp     #CH395_SINT_STAT_CONNECT
    beq     @connected
    ldx     save_x
    inx
    cpx     #$FF
    bne     @waiting_for_connection
    dey
    bne     @waiting_for_connection
    lda     #ECONNREFUSED
    rts

@connected:
    lda     #$00
    rts
save_x:
    .res 1
save_socket_id:
    .res 1
.endproc
