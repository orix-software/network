.proc bind
    ; A the socket
    ; X and Y the source port (23 ?)

    sta     current_socket
    jsr     _ch395_set_sour_port_sn


    ; Open socket
    lda     current_socket
    jsr     _ch395_open_socket_sn

    ; Waiting status
@waiting_for_socket:
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_socket

    lda     current_socket ; socket 0
    jsr     _ch395_tcp_listen_sn

@waiting_for_listen:
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_listen


    rts

current_socket:
    .byte $FF

.endproc