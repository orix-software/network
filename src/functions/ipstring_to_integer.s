
    ; A & Y ptr of the string
    ; A, Y, X RES contains 4 bytes value
    ; A equals to 0 if not a valid ip

.proc convert_to_ip_string_to_binary
    sta     TR0
    sty     TR1
    jsr     @get_number
    sta     TR2
    jsr     @convert_to_ip_add_three

    jsr     @get_number
    sta     TR3
    jsr     @convert_to_ip_add_three

    jsr     @get_number
    sta     TR4
    jsr     @convert_to_ip_add_three

    jsr     @get_number
    sta     RES

    lda     TR2
    ldy     TR3
    ldx     TR4


    rts

@convert_to_ip_add_three:
    lda     TR7
    clc
    adc     TR0
    bcc     @S1
    inc     TR0+1

@S1:
    sta     TR0
    rts


@get_number:
    ldy     #$00

@L1:
    lda     (TR0),y
    beq     @end_convert
    cmp     #'.'
    beq     @end_convert
    iny
    cpy     #$04
    bne     @L1
    lda     #$00  ; No dot
    rts

@end_convert:
    sta     (TR0),y
    iny
    sty     TR7 ; Save
    lda     TR0
    ldy     TR1
    BRK_KERNEL XDECAY

    rts
.endproc
