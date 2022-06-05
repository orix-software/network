.export _dig

;CH395_SOCKET0 CH395_PROTO_TYPE_TCP 200 23


.proc _dig
    malloc 4096,main_buffer_ptr,str_oom
    sta     ptr1
    stx     ptr1+1

    lda     stack_ip_started_flag
    bne     @start

    lda     #<str_no_networking
    ldy     #>str_no_networking
    BRK_KERNEL XWSTR0
    rts

@start:


; SOCKET sock = socket(AF_INET, SOCK_STREAM, 0);
    ; A = 0
    ; Y SOCK_STREAM
    ; X : AF_INET (erased and not used)
    lda     #$00
    ldx     #AF_INET
    ldy     #SOCK_DGRAM
    jsr     socket

    sta     current_socket
    cmp     #INVALID_SOCKET
    bne     @continue
    print   @str_invalid_socket
    rts

@str_invalid_socket:
    .byte "Invalid Socket",$0A,$0D,0

@continue:
    ; A contains the id of the socket
    socket_connect 200, 53, ip_to_reach
    cmp     #$00
    beq     @opened
    cmp     #EISCONN
    bne     @is_busy
    print   @socket_already_connected_error
    jmp     @close_socket

@is_busy:
    cmp     #ENOTCONN
    print   @socket_not_connected_error
    jmp     @close_socket

@close_socket:
    ldx     current_socket
    jsr     socket_close

    rts

@opened:


    ; x socket
    ; ay buffer
    ; RES len buffer

    lda     #<26
    sta     RES

    lda     #>26
    sta     RES+1
    ldx     current_socket
    lda     #<header
    ldy     #>header



    jsr     socket_send
    cmp     #$00
    beq     @success_send

    print   @error_send
    ldx     current_socket
    jsr     @close_socket
    rts

@success_send:
    print #'A'


    ldx     current_socket
    lda     main_buffer_ptr
    ldy     main_buffer_ptr+1

    jsr     socket_recv

    pha
    sta     @number_bytes_received
    print   @str_number_of_bytes_received
    pla

    ; Diplay how byte bytes received
    ldy     #$00
    ldx     #$03
    stx     DEFAFF

    BRK_KERNEL XDECIM
    BRK_KERNEL XCRLF

    lda     main_buffer_ptr
    ldy     main_buffer_ptr+1
    sta     ptr1
    sty     ptr1+1

    ldy     #38
@L100:
    lda     (ptr1),y
    sty     save_x

    ldy     #$00
    ldx     #$03
    stx     DEFAFF

    BRK_KERNEL XDECIM

    ldy     save_x
    iny
    cpy     #38+4
    beq     @end
    print #'.'
    jmp     @L100



@end:

    ldx     current_socket
    jsr     @close_socket

    crlf
        ;0x0000:  4500 004d d974 0000 3f11 1e47 c0a8 0147
        ;0x0010:  c0a8 014d cc91 0035 0039 ba87 8b2f 0120
        ;0x0020:  0001 0000 0000 0001 046f 7269 6303 6f72
        ;0x0030:  6700 0001 0001 0000 2910 0000 0000 0000
        ;0x0040:  0c00 0a00 08b5 4756 cc5a e92f 73




@exit_get:


    rts
@number_bytes_received:
.res 2
@str_number_of_bytes_received:
    .byte "Number of bytes received",$0A,$0D,0
@error_send:
    .byte "Send error to socket",$0A,$0D,0
@str_error:
    .byte "Error",$0A,$0D,0
@socket_already_connected_error:
    .byte "Socket Already connected",$0A,$0D,0
@socket_busy_error:
    .byte "Socket Busy",$0A,$0D,0
@connection_refused_error:
    .byte "Connection refused",$0A,$0D,0
@socket_not_connected_error:
    .byte "Socket closed",$0A,$0D,0
.ifdef curl_debug
@str_bytes_from_CH395:
    .byte $0D,$0A,"Number of bytes from ch395 in buffer : ",0
@str_reading_bytes:
    .byte $0D,$0A,"Reading bytes :",0
@str_get_int_status_sn_end_download:
    .byte $0D,$0A,"End download INT socket status :",0
str_int_status_sn_after_write:
    .byte $0D,$0A,"Int status sn after write:",0
str_int_status_sn_global:
    .byte $0D,$0A,"Int status sn Global :",0
str_int_status_sn_after_tcp_connect:
    .byte $0D,$0A,"Int status sn after tcp connect:",0
str_writing:
    .byte $0D,$0A,"Writing byte : ",0
str_waiting_for_tcp_disconnect:
    .byte "Waiting for TCP disconnection with code : ",0
str_cannot_connect_to_tcp_socket:
    .byte "Can not connect to tcp (socket)",0



.endif
current_socket:
    .res 1

header:
    .byte $AA,$AA ;- ID
    .byte $01,$00  ;- Query parameters
    .byte $00,$01  ;- Number of questions
    .byte $00,$00  ;- Number of answers
    .byte $00,$00  ;- Number of authority records
    .byte $00,$00  ;- Number of additional records
query:
   ; .byte 7,$65,$78,$61,$6d,$70,$6c,$65,$03,$63,$6f,$6d,$00,$00,$01,$00,$01
    .byte $04 ;- 'example' has length 7, e
    .byte "oric"
    .byte $03
    .byte "org" 
    .byte $00    ;- zero byte to end the QNAME
    .byte $00,$01 ;- QTYPE
    .byte $00,$01 ;- QCLASS
ip_to_reach:
    .byte  192,168,1,77
    ;.byte 80,10,246,2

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

.endproc
