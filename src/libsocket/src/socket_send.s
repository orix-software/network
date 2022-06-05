;if(send(sock, buffer, strlen(buffer), 0) < 0)
;{
    ;perror("send()");
 ;   exit(errno);
;}
; X socket
; AY ptr
; RES size buffer


.proc socket_send
    stx     save_socket_id
    sta     ptr1
    sty     ptr1+1

    ldy     RES
    ldx     RES+1
    lda     save_socket_id ; socket 0
    jsr     _ch395_write_send_buf_sn


    ldx     #$00
@waiting_for_output:
    stx     save_x

    lda     save_socket_id ; socket 0
    jsr     _ch395_get_int_status_sn

    and     #CH395_SINT_STAT_SENBUF_FREE
    cmp     #CH395_SINT_STAT_SENBUF_FREE
    beq     @success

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
.endproc
