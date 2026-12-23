.include "telestrat.inc"

.include "network.inc"

.export print_dec8

.proc print_dec8
    ;;@brief Display A in decimal (0 to 255), without leading zeros (XDECIM always pads)
    ;;@inputA value to display
    ;;@modifyA
    ;;@modifyX
    ;;@modifyY
    value     := userzp + 34 ; 1 byte
    displayed := userzp + 35 ; 1 byte : != 0 when a digit was displayed

    sta     value
    lda     #$00
    sta     displayed
    ldx     #$00

@power:
    ldy     #'0'
    lda     value

@sub:
    cmp     powers_of_ten,x
    bcc     @digit
    sbc     powers_of_ten,x ; C = 1
    iny
    bne     @sub

@digit:
    sta     value
    cpy     #'0'
    bne     @display
    lda     displayed
    bne     @display
    cpx     #$02          ; Always display the last digit
    bne     @skip

@display:
    sty     displayed
    txa
    pha
    tya
    BRK_TELEMON XWR0
    pla
    tax

@skip:
    inx
    cpx     #$03
    bne     @power
    rts

powers_of_ten:
    .byte   100, 10, 1
.endproc
