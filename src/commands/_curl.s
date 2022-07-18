


.define curl_buffer_size_main_memory 4096


curl_debug_out=0

.include "../libcurl/include/curl.inc"

.proc _curl

    curl_main_argsv      := userzp    ; 2 bytes
    curl_main_argsc      := userzp+2  ; 1 byte
    curl_ip_dest         := userzp+3  ; 4 bytes
    curl_ptr1            := userzp+7  ; 2 bytes
    curl_struct_ptr      := userzp+9  ; 2 bytes
    curl_current_ptr_arg := userzp+11 ; 2 bytes
    curl_bkp_offset_src  := userzp+13 ; 1 byte
    curl_bkp_offset_dest := userzp+14 ; 1 byte


    lda     stack_ip_started_flag
    bne     @start

    lda     #<str_no_networking
    ldy     #>str_no_networking
    BRK_KERNEL XWSTR0
    rts

@start:
    ; get arg


    XMAINARGS = $2C
    XGETARGV = $2E
    BRK_KERNEL XMAINARGS
    sta     curl_main_argsv
    sty     curl_main_argsv+1

    stx     curl_main_argsc

    cpx     #$02
    beq     @ip_provided

    print   str_missing_ip
@exit:
    rts

@exit_oom:
    print @str_oom
    rts
@str_oom:
    .asciiz "OOM"

@ip_provided:
    malloc  .sizeof(curl_struct)
    cmp     #$00
    bne     @store
    cpy     #$00
    bne     @store
    beq     @exit_oom

@store:
    sta     curl_struct_ptr
    sty     curl_struct_ptr+1

    jsr     curl_init_object

    ldx     #$01 ; get arg 2 ; Get the third param
    lda     curl_main_argsv
    ldy     curl_main_argsv+1
    BRK_KERNEL XGETARGV
    sta     curl_current_ptr_arg
    sty     curl_current_ptr_arg+1

    jsr     is_a_host
    cmp     #01
    beq     @is_an_ip
    print   str_ishost

    jsr     curl_parse_url

    lda     curl_struct_ptr
    ldy     curl_struct_ptr+1
    jsr     curl_print_object

    ; Compute the ptr of hostname in curl struct and send it to resolver
    lda     curl_struct_ptr+1
    sta     curl_ptr1+1

    lda     #curl_struct::hostname
    clc
    adc     curl_struct_ptr
    bcc     @skip_inc
    inc     curl_ptr1+1
@skip_inc:
    ldy     curl_ptr1+1
    ; A and Y are set to hostname ptr of curl struct
    jsr     gethostbyname
    cmp     #$00
    bne     @resolve_ok

    print   str_cannot_resolve


    rts
@resolve_ok:

;A, X, Y, TR1
    ; now save in struct
    sty     curl_ptr1 ; Save Y
    ldy     #curl_struct::ip_dest
    sta     (curl_struct_ptr),y
    iny
    lda     curl_ptr1
    sta     (curl_struct_ptr),y
    iny
    txa
    sta     (curl_struct_ptr),y
    iny
    lda     TR1
    sta     (curl_struct_ptr),y

    lda     curl_struct_ptr
    ldy     curl_struct_ptr+1
    jsr     curl_print_object

    lda     curl_struct_ptr
    ldy     curl_struct_ptr+1
    jsr     curl_easy_perform
    rts

@is_an_ip:
    ; Checking if it's a host

    jsr     convert_to_ip_string_to_binary

    sta     curl_ip_dest
    sty     curl_ip_dest+1
    stx     curl_ip_dest+2
    lda     RES
    sta     curl_ip_dest+3

    lda     curl_ip_dest

    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM

    ; A & Y ptr of the string
    ; A, Y, X RES contains 4 bytes value
    ; A equals to 0 if not a valid ip

    ;BRK_KERNEL  XWSTR0


    malloc curl_buffer_size_main_memory,main_buffer_ptr,str_oom


    lda    #$00
    sta    iter

    ; Close socket
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_close_socket_sn

    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_clear_recv_buf_sn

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

    ldx     #$00
@waiting_for_socket:
    stx     save_x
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
    ldx     save_x
    inx
    cpx     #$20
    beq     @socket_used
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



; Waiting for connection
    ldx     #$00
@waiting_for_connection:
    stx     save_x
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn
    cmp     #$00
    beq     @closed

.ifdef curl_debug
    pha
    print   str_int_status_sn_after_tcp_connect
    pla
    pha
    ldx     #$02
    ldy     #$00
    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
    pla
.endif

    and     #CH395_SINT_STAT_CONNECT
    cmp     #CH395_SINT_STAT_CONNECT
    beq     @closed
    ldx     save_x
    inx
    cpx     #$FF
    bne     @waiting_for_connection

.ifdef curl_debug
    print str_cannot_connect_to_tcp_socket
.endif
    rts

@closed:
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

.ifdef curl_debug
    print   str_int_status_sn_after_write
.endif

@waiting_for_output:
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn

.ifdef curl_debug
    pha
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
    pla
.endif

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

    unlink (ptr1)

    fopen   (ptr1), O_WRONLY|O_CREAT ;  ,,fd,str_oom ; [,oom_msg_ptr] [,fail_value]
    cmp     #$FF
    bne     @filefound
    cpx     #$FF
    bne     @filefound
    ; error filenotfound
    rts

@filefound:
    sta     fp_curl
    stx     fp_curl+1


;SINT_STAT_RECV
@restart_read_interrupt_socket:
    ldx     #$00
@read_bytes_test:
    stx     save_x

    jsr     _ch395_get_glob_int_status

.ifdef curl_debug_out
    sta     status_socket
    print   str_int_status_sn_global
    lda     status_socket
    ldy     #$00
    ldx     #$20 ;
    stx     DEFAFF
    ldx     #$02
    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
    lda     status_socket
.endif

    and     #CH395_GINT_STAT_SOCK0
    cmp     #CH395_GINT_STAT_SOCK0
    beq     @read_buffer


    ldx     save_x
    inx
    cpx     #16
    bne     @read_bytes_test
    jmp     @exit_get

    rts

@read_buffer:

    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn

.ifdef curl_debug
    pha
.endif

    and     #CH395_SINT_STAT_RECV
    cmp     #CH395_SINT_STAT_RECV
    beq     @read_buffer_here

.ifdef curl_debug
    pla
    ldy     #$00
    ldx     #$03
    stx     DEFAFF

    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
.endif
    jmp     @restart_read_interrupt_socket
    rts
   ; bne     @read_bytes_test

@read_buffer_here:
    lda     #CH395_SOCKET0 ; socket 0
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

.ifdef curl_debug
    print   @str_bytes_from_CH395
    ldy     length_receveived+1
    lda     length_receveived
    ldx     #$03
    stx     DEFAFF

    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
.endif
    ; Read buffer

    ldx     length_receveived+1
    ldy     length_receveived

    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_read_recv_buf_sn

    jsr     @write_file

    jmp     @read_bytes_test

@exit_get:
    fclose (fp_curl)

    ; get status
    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn

.ifdef curl_debug
    pha
    print   @str_get_int_status_sn_end_download
    ldy     #$00
    pla

    ldx     #$03
    stx     DEFAFF

    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
.endif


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

    lda     #CH395_SOCKET0 ; socket 0
    jsr     _ch395_get_int_status_sn
    cmp     #$00 ; Buffer disabled ?
    beq     @close_socket
.ifdef curl_debug
    pha
    print   str_waiting_for_tcp_disconnect
    pla
    pha


    ldy     #$00
    ldx     #$20 ;
    stx     DEFAFF
    ldx     #$00
    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF
    pla
.endif
    cmp     #CH395_SINT_STAT_DISCONNECT
    bne     @connection_tcp_disconnect

@close_socket:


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
.ifdef curl_debug
    lda     length_receveived
    ldy     length_receveived+1
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM
.endif

;    print   str_writing

    lda     main_buffer_ptr
    sta     ptr1
    lda     main_buffer_ptr+1
    sta     ptr1+1

   ; fwrite ptr1, length_receveived, 1, fp_curl
    ;rts

  ;  fwrite ptr, size, count, fp

   ; rts
    lda     main_buffer_ptr
    sta     PTR_READ_DEST

    lda     main_buffer_ptr+1
    sta     PTR_READ_DEST+1

    ldx     fp_curl  ; Only One byte
    lda     length_receveived
    ldy     length_receveived+1

    BRK_KERNEL XFWRITE
    rts
str_missing_ip:
    .byte "Missing IP",$0A,$0D,0
str_int_status_sn_global:
    .byte "Int status sn Global :",0
.ifdef curl_debug
@str_bytes_from_CH395:
    .byte $0D,$0A,"Number of bytes from ch395 in buffer : ",0
@str_reading_bytes:
    .byte $0D,$0A,"Reading bytes :",0
@str_get_int_status_sn_end_download:
    .byte $0D,$0A,"End download INT socket status :",0
str_int_status_sn_after_write:
    .byte $0D,$0A,"Int status sn after write:",0

str_int_status_sn_after_tcp_connect:
    .byte $0D,$0A,"Int status sn after tcp connect:",0
str_writing:
    .byte $0D,$0A,"Writing byte : ",0
str_waiting_for_tcp_disconnect:
    .byte "Waiting for TCP disconnection with code : ",0
str_cannot_connect_to_tcp_socket:
    .byte "Can not connect to tcp (socket)",0
.endif

fp_curl:
    .res 2
ip_to_reach:
    .byte  $c0,$A8,$08,199

urlToCall:
    .byte "GET /",$0D,$0A,$0D,$0A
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
status_socket:
    .res 1
save_x:
    .res 1
str_ishost:
    .asciiz "Is host!"
str_cannot_resolve:
    .byte "Can not resolv",$0A,$0D,$00
.include "../libcurl/curl_print_object.s"
.include "../libcurl/curl_parse_url.s"
.include "../libcurl/curl_init_object.s"
.include "../libcurl/curl_easy_perform.s"

.endproc
