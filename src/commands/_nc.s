.proc _nc
    ;echo ‘<14>_sourcehost_ messagetext’ | nc -v -u -w 0 _syslog-host_ 514

    nc_main_argsv     := userzp ; 2 bytes
    nc_main_argsc     := userzp+2
    nc_nb_ip          := userzp+3 ; 4 bytes
    nc_ptr1           := userzp+7 ; 2 bytes
    nc_ptr2           := userzp+9 ; 2 bytes
    nc_ip_byte        := userzp+11 ; 4 bytes
    nc_dest_port_byte := userzp+15 ; 2 bytes
    nc_length_arg     := userzp+17 ; 4 bytes

    XMAINARGS = $2C
    XGETARGV = $2E


    lda     #$00 ; return args with cut
    BRK_KERNEL XMAINARGS
    sta     nc_main_argsv
    sty     nc_main_argsv+1

    stx     nc_main_argsc

   ; cpx     #$03
    ;bne     @missing_all

    ldx     #$01 ; get arg 2 ; Get the third param
    lda     nc_main_argsv
    ldy     nc_main_argsv+1

    BRK_KERNEL XGETARGV


    sta     nc_ptr1
    sty     nc_ptr1+1

    ; get param check @arg_udp
    ldy     #$0
@loop_arg_udp:
    lda     (nc_ptr1),y
    cmp     @arg_udp,y
    bne     @error
    iny
    cpy     #02
    bne     @loop_arg_udp

    ; Check -s flag
    ldx     #$04 ; get arg 2 ; Get the third param
    lda     nc_main_argsv
    ldy     nc_main_argsv+1

    BRK_KERNEL XGETARGV


    sta     nc_ptr1
    sty     nc_ptr1+1

    ldy     #$00

@loop_arg_message:
    lda     (nc_ptr1),y
    cmp     @arg_message,y
    bne     @error
    iny
    cpy     #02
    bne     @loop_arg_message

    ; get the arg now

    ldx     #$05 ; get arg 2 ; Get the third param
    lda     nc_main_argsv
    ldy     nc_main_argsv+1

    BRK_KERNEL XGETARGV


    sta     nc_ptr2
    sty     nc_ptr2+1

    lda     #$00            ; Init to 0
    sta     nc_length_arg

    ; Count the length

    ldy     #$00
@L1:
    lda     (nc_ptr2),y
    beq     @out
    inc     nc_length_arg
    iny
    bne     @L1

@out:

    ldx     #$02 ; get host
    lda     nc_main_argsv
    ldy     nc_main_argsv+1

    BRK_KERNEL XGETARGV


    sta     nc_ptr1
    sty     nc_ptr1+1

    jsr     convert_to_ip_string_to_binary
    cmp     #$00

    beq     @is_not_and_ip
    sta     nc_ip_byte

    sty     nc_ip_byte+1
    stx     nc_ip_byte+2
    lda     RES
    sta     nc_ip_byte+3
    jsr     nc_debug

    ldx     #$03 ; get host
    lda     nc_main_argsv
    ldy     nc_main_argsv+1

    BRK_KERNEL XGETARGV


    sta     nc_ptr1
    sty     nc_ptr1+1

    BRK_KERNEL XDECAY ; get port

    sta     nc_dest_port_byte
    sty     nc_dest_port_byte+1

    ldx     #$02
    stx     DEFAFF
    ;ldy     #$00
    BRK_KERNEL XDECIM

    jsr     send
    rts

@error:
    print @str_error_arg
    crlf
    rts

@is_not_and_ip:
    rts

@arg_udp:
    .asciiz "-u"

@arg_message:
    .asciiz "-s"

@missing_all:
    jsr     @error
    rts

@str_error_arg:
    .asciiz "Error arg missing -u"

send:
main_buffer_ptr:= HRS1
    malloc 4096,main_buffer_ptr,str_oom
    sta     RES
    stx     RES+1

    lda     stack_ip_started_flag
    bne     @start

.ifdef debug_nc
    lda     #<str_no_networking
    ldy     #>str_no_networking
    BRK_KERNEL XWSTR0
.endif

    rts

@start:
    ; init buffer
    ldy     #$00
    lda     #$00

@L300:
    sta     (RES),y
    iny
    cpy     #38+8
    bne     @L300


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

.ifdef debug_nc
    print   @str_invalid_socket
.endif

    jmp     @close_socket_without_free_xmainargs


.ifdef debug_nc
@str_invalid_socket:
    .byte "Invalid Socket",$0A,$0D,0
.endif

@continue:
    ; A contains the id of the socket
    socket_connect 200, 514, nc_ip_byte
    cmp     #$00
    beq     @opened
    cmp     #EISCONN
    bne     @is_busy

.ifdef debug_nc
    print   @socket_already_connected_error
.endif

    jmp     @close_socket

@is_busy:
    cmp     #ENOTCONN

    jmp     @close_socket

@close_socket:
@close_socket_without_free_xmainargs:
    ldx     current_socket
    jsr     socket_close

    lda     #$00   ; Return null
    tay

    rts

@opened:


    ; x socket
    ; ay buffer
    ; RES len buffer

    lda     nc_length_arg
    sta     RES

    lda     #$00
    sta     RES+1
    ldx     current_socket
    lda     nc_ptr2
    ldy     nc_ptr2+1

    jsr     socket_send
    cmp     #$00
    beq     @success_send

.ifdef debug_nc
    print   @error_send
.endif

@success_send:
    jmp     @close_socket

current_socket:
    .res 1

nc_debug:

    lda     nc_ip_byte
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM

    print   #'.'
    lda     nc_ip_byte+1
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM

    print   #'.'
    lda     nc_ip_byte+2
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM

    print   #'.'
    lda     nc_ip_byte+3
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM
    crlf
    rts
.endproc
