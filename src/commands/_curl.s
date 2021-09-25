
.define curl_buffer 5

.define curl_buffer_size_main_memory 4096

.proc _curl
    lda     stack_ip_started_flag
    bne     @start

    lda     #<str_no_networking
    ldy     #>str_no_networking
    BRK_KERNEL XWSTR0
    rts

@start:
    malloc curl_buffer_size_main_memory,main_buffer_ptr,str_oom
    
    lda    #$01
    sta    getFinished

    lda    #$00
    sta    iter

    ; Close socket
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_close_socket_sn

    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_clear_recv_buf_sn

;@socket_buffer_cleared:
    ;lda     #CH395_SOCKET0 ; socket 0
    ;jsr     _ch395_get_cmd_status
    ;cmp     #CH395_ERR_SUCCESS
    ;bne     @socket_buffer_cleared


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
    ldx     #$02
    ldy     #$00
    BRK_KERNEL XDECIM
    lda     #'A'
    BRK_KERNEL XWR0
    
    pla
    cmp     #CH395_ERR_USE
    beq     @socket_used
    cmp     #CH395_ERR_BUSY
    bne     @check_socket_others_err

    lda     #<str_socket_busy
    ldy     #>str_socket_busy
    BRK_KERNEL XWSTR0
    jmp     @waiting_for_socket
@socket_used:
    print   str_socket_use
    rts
@check_socket_others_err:    
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_socket
    
    jsr     _ch395_tcp_connect_sn
@waiting_for_tcp_connect:
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_tcp_connect


    print   str_int_status_sn_after_tcp_connect
; Waiting for connection
@waiting_for_connection:
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn
    pha
    ldx     #$02
    ldy     #$00
    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
    pla   
    and     #CH395_SINT_STAT_CONNECT
    cmp     #CH395_SINT_STAT_CONNECT
    bne     @waiting_for_connection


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

    print   str_int_status_sn_after_write
@waiting_for_output:
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn   
    pha
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
    pla   
    and     #CH395_SINT_STAT_SENBUF_FREE
    cmp     #CH395_SINT_STAT_SENBUF_FREE
    bne     @waiting_for_output


    lda     main_buffer_ptr
    sta     ptr1
    lda     main_buffer_ptr+1
    sta     ptr1+1

    ; Copy filename to buffer

    ldy     #$00
@loop_copy:    
    lda     filename,y
    beq     @out
    sta     (ptr1),y
    iny     
    bne     @loop_copy
@out:    
    sta     (ptr1),y
    fopen   (ptr1), O_WRONLY ;  ,,fd,str_oom ; [,oom_msg_ptr] [,fail_value]
    cmp     #$FF
    bne     @filefound
    cpx     #$FF
    bne     @filefound    
    beq     @filenotfound

@filefound:
@read_bytes_test:
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_recv_len_sn
    
    cmp     #$00
    bne     @store
    cpx     #$00
    bne     @store
    jmp     @exit_get


@store:
    sta     length_receveived
    stx     length_receveived+1

   ; print   @str_bytes_from_CH395
    ldy     length_receveived+1
    lda     length_receveived
    ldx     #$03
    stx     DEFAFF
    
    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
    ; Read buffer



    ; Here the size of the buffer is less than the last byte to read, then we set the last bytes in to X and y






@read_ch395_buffer:
    
	lda    #>curl_buffer
    cmp    length_receveived+1
    bcc    @use_default_size_buffer
    lda    #<curl_buffer
    cmp    length_receveived
    bcc    @use_default_size_buffer

  ;  jmp    @use_default_size_buffer
@use_size_buffer_length:
    lda    #$00
    sta    getFinished

    ;lda    #'X'
    ;BRK_KERNEL XWR0

    ;lda     length_receveived
    ;ldy     length_receveived+1
    ;ldx     #$03
    ;stx     DEFAFF
    ;BRK_KERNEL XDECIM

    lda     #<curl_buffer
    ;ldy     #>curl_buffer


    ldx    length_receveived+1
    ldy    length_receveived
    jmp    @set_dest_buffer
@filenotfound:
    rts

@use_default_size_buffer:
    ;lda     #<curl_buffer
    ;ldy     #>curl_buffer
    ;ldx     #$03
    ;stx     DEFAFF
    ;BRK_KERNEL XDECIM



    ldx     #>curl_buffer
    ldy     #<curl_buffer

@set_dest_buffer:    

    stx     bytes_read+1
    sty     bytes_read

    ;lda     #<buffer
    ;sta     ptr1
    ;lda     #>buffer
    ;sta     ptr1+1

    ;lda     main_buffer_ptr
    ;sta     ptr1
    ;lda     main_buffer_ptr+1
    ;sta     ptr1+1

    

    

    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_read_recv_buf_sn


    ; Now displays
    ;ldx     #$00
;@L12:    
    ;lda     buffer,x
    ;BRK_KERNEL XWR0
    ;inx
    ;cpx     #curl_buffer
    ;bne     @L12
    lda     getFinished
    beq     @next_buffer


    jsr     @write_file


    ; update ptr1
    lda     bytes_read
    clc 
    adc     ptr1
    bcc     @do_not_inc
    inc     ptr1+1
@do_not_inc:
    sta     ptr1


    lda     length_receveived

	sec				; set carry for borrow purpose
	sbc     #<curl_buffer		; perform subtraction on the LSBs
	sta     length_receveived

	lda     length_receveived+1			; do the same for the MSBs, with carry
	sbc     #>curl_buffer			; set according to the previous result
	sta     length_receveived+1

    
    ;lda     #' '
    ;BRK_KERNEL XWR0
    ;lda     length_receveived
    ;ldy     length_receveived+1
    ;ldx     #$03
    ;stx     DEFAFF
    ;BRK_KERNEL XDECIM
    ;BRK_KERNEL XCRLF

       ; BRK_KERNEL XRDW0            ; read keyboard
	jmp     @read_ch395_buffer
@next_buffer:
    lda    #$01
    sta    getFinished    
    ;lda     iter
    ;ldy    #$00
    ;ldx     #$03
    ;stx     DEFAFF
    ;BRK_KERNEL XDECIM

  ;  inc    iter
    jmp     @read_bytes_test
    ; Remove curl buffer

    ; read next buffer
@exit_get:
    
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_clear_recv_buf_sn

@socket_buffer_cleared:
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @socket_buffer_cleared

; Disconnect now

    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_tcp_disconnect_sn    

@socket_tcp_disconnect:
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_cmd_status
    cmp     #CH395_ERR_SUCCESS
    bne     @socket_tcp_disconnect

; Now wait for tcp disconnection

@connection_tcp_disconnect:
    print   str_waiting_for_tcp_disconnect
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn 
    cmp     #CH395_SINT_STAT_DISCONNECT
    bne     @connection_tcp_disconnect

    ;fclose (fd)


    ; Close socket
    lda     #CH395_SOCKET0 
    jsr     _ch395_close_socket_sn

    rts
@received_bytes:
    
    ;lda     length_receveived
    ;ldy     length_receveived+1
    ;ldx     #$02
    ;stx     DEFAFF
    ;BRK_KERNEL XDECIM
    ;BRK_KERNEL XCRLF
    rts

@write_file:
    ; [IN] AY contains the length to write
; [IN] PTR_READ_DEST must be set because it's the ptr_dest
; [MODIFIED] TR0,PTR_READ_DEST, YA
; fwrite( void * restrict buffer, size_t blocSize, FILE * restrict stream );
; [UNCHANGED] X
    ;lda     bytes_read
    ;ldy     bytes_read+1
    ;ldx     #$03
    ;stx     DEFAFF
    ;BRK_KERNEL XDECIM

;    print   str_writing


    lda     ptr1
    sta     PTR_READ_DEST

    lda     ptr1+1
    sta     PTR_READ_DEST+1
    
   ; ldx     fd  ; Only One byte
    lda     bytes_read
    ldy     bytes_read+1
    
    BRK_KERNEL XFWRITE
    rts    
@str_bytes_from_CH395:
    .byte $0D,$0A,"Number of bytes from ch395 in buffer :",0    



@str_reading_bytes:
    .byte $0D,$0A,"Reading bytes :",0
getFinished:
    .byte 1

str_waiting_for_tcp_disconnect:
    .byte "Waiting for TCP disconnection",0


ip_to_reach:
    .byte  $c0,$A8,$01,$4D

urlToCall:
    .byte "GET /",$0D,$0A,$0D,$0A
buffer:
    .res    curl_buffer
length_receveived:
    .res 2
iter:
    .res 1
main_buffer_ptr:
    .res 2        
bytes_read:
    .res 2
filename:
    .asciiz "index.htm"
fd:
    .res 2    
str_int_status_sn_after_write:
    .byte $0D,$0A,"Int status sn after write:",0    
str_int_status_sn_after_tcp_connect:
    .byte $0D,$0A,"Int status sn after tcp connect:",0    

str_writing:
    .byte $0D,$0A,"Writing byte : ",0    
    
.endproc
