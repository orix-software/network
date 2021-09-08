
.define curl_buffer 200

.proc _curl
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
    ldy     #<ip_to_reach
    ldx     #>ip_to_reach
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_set_ip_addr_sn

    ; dest port
    lda     #CH395_SOCKET0 ; socket 0
    ldx     #>80
    ldy     #<80
    jsr     _ch395_set_des_port_sn
    
    ; source port
    lda     #CH395_SOCKET0 ; socket 0
    ldx     #>200
    ldy     #<200
    jsr     _ch395_set_sour_port_sn    
    
    ; Open socket
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_open_socket_sn

    ; Waiting status 
@waiting_for_socket:
    jsr     _ch395_get_cmd_status
    pha
    BRK_KERNEL XDECIM
    BRK_KERNEL XWR0
    pla

    cmp     #CH395_ERR_BUSY
    bne     @check_socket_others_err

    lda     #<str_socket_busy
    ldy     #>str_socket_busy
    BRK_KERNEL XWSTR0
    jmp     @waiting_for_socket

@check_socket_others_err:    
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_socket
    
    jsr     _ch395_tcp_connect_sn

@socket_opened:
    lda     #'T'    
    BRK_KERNEL XWR0

    
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @socket_opened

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

str_socket_busy:
    .byte "Socket busy",$0D,$0A,$00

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

.endproc
