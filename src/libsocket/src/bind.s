
.import ch395_set_sour_port_sn
.import ch395_open_socket_sn
.import ch395_get_cmd_status
.import ch395_tcp_listen_sn
.import ch395_get_cmd_status


.proc bind
    ; A the socket
    ; X and Y the source port (23 ?)

    sta     current_socket
    jsr     ch395_set_sour_port_sn


    ; Open socket
    lda     current_socket
    jsr     ch395_open_socket_sn

    ; Waiting status
@waiting_for_socket:
    jsr     ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_socket

    lda     current_socket ; socket 0
    jsr     ch395_tcp_listen_sn

@waiting_for_listen:
    jsr     ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_listen


    rts

current_socket:
    .byte $FF

.endproc