

.proc _ping

    ping_main_argsv := userzp ; 2 bytes
    ping_main_argsc := userzp+2

    ping_nb_ip      := userzp+3 ; 4 bytes

    ping_ptr1       := userzp+7 ; 2 bytes

    ping_ip_byte      := userzp+11 ; 4 bytes

    XMAINARGS = $2C
    XGETARGV = $2E
    BRK_KERNEL XMAINARGS
    sta     ping_main_argsv
    sty     ping_main_argsv+1

    stx     ping_main_argsc

    cpx     #$01
    beq     @usage

    ldx     #$01 ; get arg 2 ; Get the third param
    lda     ping_main_argsv
    ldy     ping_main_argsv+1

    BRK_KERNEL XGETARGV


    sta     ping_ptr1
    sty     ping_ptr1+1

    jsr     convert_to_ip_string_to_binary
    cmp     #$00

    beq     @is_not_and_ip
    sta     ping_ip_byte

    sty     ping_ip_byte+1
    stx     ping_ip_byte+2
    lda     RES
    sta     ping_ip_byte+3

    lda     ping_ip_byte
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM

    print   #'.'
    lda     ping_ip_byte+1
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM

    print   #'.'
    lda     ping_ip_byte+2
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM

    print   #'.'
    lda     ping_ip_byte+3
    ldx     #$02
    stx     DEFAFF
    ldy     #$00
    BRK_KERNEL XDECIM
    crlf



@end:



    rts
@is_not_and_ip:
    print       @str_is_not_and_ip
    rts

@usage:
    print   @str_destination_address_require
    crlf
    rts



@str_destination_address_require:
    .asciiz "ping: usage error: Destination address require"
@str_is_not_and_ip:
    .asciiz "Is not an ip"
.endproc
