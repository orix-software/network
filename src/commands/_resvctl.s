.proc _resvctl

    resvctl_main_argsv := userzp ; 2 bytes
    resvctl_main_argsc := userzp+2

    resvctl_ip_dest      := userzp+3 ; 4 bytes

    resvctl_ptr1       := userzp+7 ; 2 bytes

    resvctl_ip_byte      := userzp+11 ; 4 bytes


    XMAINARGS = $2C
    XGETARGV = $2E

    initmainargs resvctl_main_argsv, resvctl_main_argsc, 0

    cpx     #$03
    beq     check_options

    cpx     #$01
    beq     print_dns_server

print_usage:
    print   usage
    crlf
    rts

check_options:
    ; get first arg ?

    getmainarg #1, (resvctl_main_argsv)
    sta     resvctl_ptr1
    sty     resvctl_ptr1+1


   ; get param check @arg_route
    ldy     #$00

loop_arg_d:
    lda     (resvctl_ptr1),y
    cmp     arg_d,y
    bne     print_usage
    iny
    cpy     #02
    bne     loop_arg_d

    ; Get ip if arg_d is ok
    getmainarg #2, (resvctl_main_argsv)
    sta     resvctl_ptr1
    sty     resvctl_ptr1+1

    ; A & Y ptr of the string
    ; A, Y, X RES contains 4 bytes value
    ; A equals to 0 if not a valid ip

    jsr     convert_to_ip_string_to_binary
    sta     dns1
    sty     dns1+1
    stx     dns1+2
    lda     RES
    sta     dns1+3

print_dns_server:
    print str_dns_server

    lda     dns1
    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM

    print #'.'
    lda     dns1+1
    ldy     #$00
    ldx     #$03
    stx     DEFAFF

    BRK_KERNEL XDECIM
    print #'.'

    lda     dns1+2
    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM
    print #'.'


    lda     dns1+3
    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM
    crlf
    rts

str_dns_server:
    .asciiz "DNS SERVER : "

usage:
    .asciiz "resvctl -d mydnsserverip"

arg_d:
    .asciiz "-d"
.endproc
