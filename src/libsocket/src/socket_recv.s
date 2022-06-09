
;if((n = recv(sock, buffer, sizeof buffer - 1, 0)) < 0)
;{
    ;perror("recv()");
    ;exit(errno);
;}


; X socket
; AY ptr
; RES size buffer

.proc socket_recv
    ;socket_test
    stx     save_socket_id
    sta     ptr1
    sty     ptr1+1

    lda     CH395_GINT_STAT_SOCKX,X
    sta     socket_test


    ;CH395_GINT_STAT_SOCK0


;SINT_STAT_RECV
@restart_read_interrupt_socket:
    ldx     #$00
@read_bytes_test:
    stx     save_x

    jsr     _ch395_get_glob_int_status


;.ifdef debug_socket
    pha

   ; ldy     #$00
   ; ldx     #$03
   ; stx     DEFAFF

  ;  BRK_KERNEL XDECIM


    pla
;.endif


    and     socket_test
    cmp     socket_test
    beq     @read_buffer


    ldy      #$10
@wait:
    dey
    bne     @wait


    ldx     save_x

    inx
    cpx     #255            ; Ne pas faire moins car l'interruption peut mettre du temps
    bne     @read_bytes_test
    jmp     @exit_get

    rts

@read_buffer:

    lda     save_socket_id ; socket 0
    jsr     _ch395_get_int_status_sn



    and     #CH395_SINT_STAT_RECV
    cmp     #CH395_SINT_STAT_RECV
    beq     @read_buffer_here


    jmp     @restart_read_interrupt_socket
    rts


@read_buffer_here:

    lda     save_socket_id ; socket 0
    jsr     _ch395_get_recv_len_sn

@store:
    cmp     #$00
    bne     @continue_reading
    cpx     #$00
    bne     @continue_reading
    jmp     @exit_get

@continue_reading:
    sta     length_receveived
    stx     length_receveived+1


    ; Read buffer

    ldx     length_receveived+1
    ldy     length_receveived

    lda     save_socket_id ; socket 0
    jsr     _ch395_read_recv_buf_sn

    lda     length_receveived
    ldx     length_receveived+1

    rts
@exit_get:
    lda     #$FF


    rts
length_receveived:
    .res 2
socket_test:
    .res 1
save_x:
    .res 1
save_socket_id:
    .res 1
.endproc

CH395_GINT_STAT_SOCKX:
    .byte   CH395_GINT_STAT_SOCK0
    .byte   CH395_GINT_STAT_SOCK1
    .byte   CH395_GINT_STAT_SOCK2
    .byte   CH395_GINT_STAT_SOCK3
    ;.byte   CH395_GINT_STAT_SOCK4
    ;.byte   CH395_GINT_STAT_SOCK5
    ;.byte   CH395_GINT_STAT_SOCK6
    ;.byte   CH395_GINT_STAT_SOCK7
