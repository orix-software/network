
.proc _videotx


    videotex_main_argsv := userzp ; 2 bytes
    videotex_main_argsc := userzp+2

    videotex_ip_dest      := userzp+3 ; 4 bytes

    videotex_ptr1       := userzp+7 ; 2 bytes

    videotex_ip_byte      := userzp+11 ; 4 bytes

    videotex_dest_port_byte := userzp+15 ; 4 bytes



    lda     #$00
    ldx     #AF_INET
    ldy     #CH395_PROTO_TYPE_TCP
    jsr     socket

    cmp     #INVALID_SOCKET
    bne     @continue

    rts

@continue:
    sta     current_socket


    XMAINARGS = $2C
    XGETARGV = $2E

    lda     #$00 ; return args with cut
    BRK_KERNEL XMAINARGS
    sta     videotex_main_argsv
    sty     videotex_main_argsv+1

    stx     videotex_main_argsc

    print   @str_videotex
    jmp     @ip_provided

    cpx     #$02
    beq     @ip_provided

    print   str_missing_ip

    rts
@str_videotex:
    .byte "Browser connecting to : ",$0a,$0d,$00
@ip_provided:

    lda     #63
    sta     $b7f8
    sta     $b7f9
    sta     $b7fa
    sta     $b7fb
    sta     $b7fc
    sta     $b7fd
    sta     $b7fe
    sta     $b7ff


    ldx     #$01 ; get arg 2 ; Get the third param
    lda     videotex_main_argsv
    ldy     videotex_main_argsv+1
    BRK_KERNEL XGETARGV

    ;jsr     convert_to_ip_string_to_binary

    lda     #192
    sta     videotex_ip_dest
   ; sta     server
    ldy     #168
    sty     videotex_ip_dest+1
 ;   sty     server+1
    ldx     #8
    stx     videotex_ip_dest+2
  ;  stx     server+2
    lda     RES
 ;   sta     server+3
    lda     #199
    sta     videotex_ip_dest+3

    lda     videotex_ip_dest
    ldy     #$00
    ldx     #$02
    stx     DEFAFF
    BRK_KERNEL XDECIM
    print #'.'

    lda     videotex_ip_dest+1
    ldy     #$00
    ldx     #$02
    stx     DEFAFF
    BRK_KERNEL XDECIM
    print #'.'

    lda     videotex_ip_dest+2
    ldy     #$00
    ldx     #$02
    stx     DEFAFF
    BRK_KERNEL XDECIM
    print #'.'

    lda     videotex_ip_dest+3
    ldy     #$00
    ldx     #$02
    stx     DEFAFF
    BRK_KERNEL XDECIM



    lda     current_socket

    ; A contains the id of the socket
    socket_connect 201, 80, server
    cmp     #$00
    beq     @opened
    cmp     #ECONNREFUSED
    bne     @check_connect
    print   str_connection_refused
    crlf
    jmp     @close_socket
    rts
@check_connect:
    pha
    print #'F'
    pla

    cmp     #EISCONN
    bne     @is_busy



    jmp     @close_socket

@is_busy:
    cmp     #ENOTCONN
    pha
    print #'F'
    pla
    jmp     @close_socket

@close_socket:

    ldx     current_socket
    jsr     socket_close

    lda     #$00   ; Return null
    tay

    rts

@opened:

    print #'C'

    ; get page :

    ; X socket
; AY ptr
; RES size buffer

    

    lda     #<filenameToGet
    ldy     #>filenameToGet
    BRK_KERNEL XWSTR0

    lda     #<filenameToGet
    ldy     #>filenameToGet
    jsr     count_length
    iny
    ldy     #18
    sty     RES
    lda     #$00
    sta     RES+1

    ldx     current_socket
    lda     #<filenameToGet
    ldy     #>filenameToGet
    jsr     socket_send

    jsr     _clrscr_text

; X socket
; AY ptr

    ldx     current_socket

    lda     #<$bb80
    ldy     #>$bb80
    jsr     socket_recv


    lda     current_socket
    jsr     _ch395_clear_recv_buf_sn

    ldx     current_socket
    jsr     socket_close

    rts

count_length:
    sta     videotex_ptr1
    sty     videotex_ptr1+1
    ldy     #$00
@L200:
    lda     (videotex_ptr1),y
    beq     @out
    iny
    bne     @L200
@out:
    ; Y is the length
    rts


str_missing_ip:
    .byte "Missing server address",$0A,$0D,0

current_socket:
    .res 1
str_connection_refused:
    .asciiz "Connection refused"
server:
    .byte 192,168,8,199
filenameToGet:
    .byte "GET /index.hlp",$0D,$0A,$0D,$0A
.endproc
