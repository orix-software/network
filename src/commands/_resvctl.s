.proc _resvctl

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
.endproc
