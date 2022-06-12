
.proc _videotx


    videotex_main_argsv := userzp ; 2 bytes
    videotex_main_argsc := userzp+2

    videotex_ip_dest      := userzp+3 ; 4 bytes

    videotex_ptr1       := userzp+7 ; 2 bytes

    videotex_ip_byte      := userzp+11 ; 4 bytes

    videotex_dest_port_byte := userzp+15 ; 4 bytes



    lda     #$00
    ldx     #AF_INET
    ldy     #SOCK_STREAM
    jsr     socket

    sta     current_socket
    cmp     #INVALID_SOCKET
    bne     @continue

    rts

@continue:



    XMAINARGS = $2C
    XGETARGV = $2E
    BRK_KERNEL XMAINARGS
    sta     videotex_main_argsv
    sty     videotex_main_argsv+1

    stx     videotex_main_argsc

    jmp     @ip_provided

    cpx     #$02
    beq     @ip_provided

    print   str_missing_ip

    rts

@ip_provided:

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
    ldx     #1
    stx     videotex_ip_dest+2
  ;  stx     server+2
    lda     RES
 ;   sta     server+3
    lda     #77
    sta     videotex_ip_dest+3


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


    rts

str_missing_ip:
    .byte "Missing server address",$0A,$0D,0

current_socket:
    .res 1
str_connection_refused:
    .asciiz "Connection refused"
server:
    .byte 192,168,1,77
.endproc
