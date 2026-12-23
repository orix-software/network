.import ch395_write_send_buf_sn
.import ch395_get_int_status_sn

.proc socket_send

; Input :
; - X  : socket_id
; - AY : ptr of the buffer  (16 bits)
; - RES : size of the buffer (16 bits)

; Output
; AX : length
; Y : error type

    sta     ptr1
    sty     ptr1+1
    stx     save_socket_id

    ldy     RES
    ldx     RES+1
    lda     save_socket_id ; socket 0
    jsr     ch395_write_send_buf_sn

    ldx     #$00

@waiting_for_output:
    stx     save_x

    lda     save_socket_id ; socket 0
    jsr     ch395_get_int_status_sn

    and     #CH395_SINT_STAT_SENBUF_FREE
    cmp     #CH395_SINT_STAT_SENBUF_FREE
    beq     @success

.ifdef SOCKET_SEND_DEBUG
    print   str_debug_socket_send
    print   str_debug_socket_send_waiting_send_buffer
    crlf
.endif

    ldx     save_x
    inx
    cpx     #$FF
    bne     @waiting_for_output

    lda     #$01        ; Error
    rts

@success:
    lda     #$00  ; success
    rts

save_x:
    .res 1

save_socket_id:
    .res 1

str_debug_socket_send:
    .asciiz "[libsocket/socket_send.s] "

str_debug_socket_send_waiting_send_buffer:
    .asciiz "Waiting to have buffer send empty ..."
.endproc
