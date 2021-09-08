.proc _telnetd
    lda     stack_ip_started_flag
    bne     @start

    lda     #<str_no_networking
    ldy     #>str_no_networking
    BRK_KERNEL XWSTR0
    rts

@start:
    ; Close socket
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_close_socket_sn

  ;  lda     #CH395_SOCKET0 ; socket 0
   ; jsr     _ch395_clear_recv_buf_sn


; Set proto
    lda     #CH395_SOCKET0
    ldx     #CH395_PROTO_TYPE_TCP
    jsr     _ch395_set_proto_type_sn

    ; Set ip address
    ;ldy     #<ip_to_reach
    ;ldx     #>ip_to_reach
    ;lda     #CH395_SOCKET0 ; socket 0
    ;jsr     _ch395_set_ip_addr_sn

    ; dest port
    lda     #CH395_SOCKET0 ; socket 0
    ldx     #>23
    ldy     #<23
    jsr     _ch395_set_des_port_sn
    
    ; source port
    ;lda     #CH395_SOCKET0 ; socket 0
    ;ldx     #>200
    ;ldy     #<200
    ;jsr     _ch395_set_sour_port_sn    
    
    ; Open socket
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_open_socket_sn

    ; Waiting status 
@waiting_for_socket:
    lda     #'O'    
    BRK_KERNEL XWR0
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_socket
    
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_tcp_listen_sn

@waiting_for_listen:
    lda     #'L'    
    BRK_KERNEL XWR0
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_listen


  ;  jsr     _ch395_tcp_connect_sn
;@socket_opened:
    ;lda     #'T'    
    ;BRK_KERNEL XWR0

@wait_connection:    

    ;lda     #CH395_SOCKET0 ; socket 0
    ;jsr     _ch395_get_int_status_sn
    jsr     _ch395_get_phy_status
    ;jsr     _ch395_get_glob_int_status
    ;stx     pouet
    pha
    ldy     #$00
    ldx     #$02
    BRK_KERNEL XDECIM
   ; lda     pouet
    ;ldy     #$00
    ;ldx     #$02
    ;BRK_KERNEL XDECIM    
    pla
    jmp     @wait_connection
    and     #CH395_SINT_STAT_CONNECT
    cmp     #CH395_SINT_STAT_CONNECT ; Success
    bne     @wait_connection

    lda     #$11
    sta     $bb80
    rts
pouet:
    .res 1
    
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
;    bne     @socket_opened

    ldx     #$00 ; FIXME socket
    lda     #CH395_PROTO_TYPE_TCP
    sta     socket_proto,x


    lda     #CH395_SOCKET0 ; socket 0
    ldx     #>urlToCall
    stx     ptr1+1
    ldx     #<urlToCall
    stx     ptr1
    ldy     #<9
    ldx     #>9
    jsr     _ch395_write_send_buf_sn

    ; Waiting for status intrrupt
@wait_response_socket:    
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn
    cmp     #$00 ; Success
    bne     @wait_response_socket

; Read now
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_recv_len_sn
    
    sta     length_receveived
    stx     length_receveived+1

    ; Read buffer

    lda     #<buffer
    sta     ptr1
    lda     #>buffer
    sta     ptr1+1

    lda     #CH395_SOCKET0 ; socket 0
    
    ldx     #>curl_buffer
    ldy     #<curl_buffer

    jsr     _ch395_read_recv_buf_sn

    ; Now displays
    ldx     #$00
@L12:    
    lda     buffer,x
    BRK_KERNEL XWR0
    inx
    cpx     #curl_buffer
    bne     @L12

    ; read next buffer

    ; Close socket
    lda     #CH395_SOCKET0 
    jsr     _ch395_close_socket_sn

    rts


str_no_networking:
    .byte "Network is not started",$0D,$0A,$00

ip_to_reach:
    .byte  $c0,$A8,$01,$4B

urlToCall:
    .byte "GET /",$0D,$0A,$0D,$0A
buffer:
    .res    curl_buffer
length_receveived:
    .res 2

    rts
.endproc
