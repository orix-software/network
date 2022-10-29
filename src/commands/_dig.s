
;debug_dig = 1

.proc _dig

    XMAINARGS = $2C
    XGETARGV = $2E

    save_argc:= userzp
    save_argv:= userzp+2
    savex :=  userzp+3
    savey :=  userzp+4
    savea :=  userzp+5
    savetr1 :=  userzp+6

    lda     #$00 ; return args with cut
    BRK_KERNEL XMAINARGS

    stx     save_argc
    sta     save_argv
    sty     save_argv+1

    cpx     #02 ; One arg ?
    beq     @continue_dig
    print   @str_missing_arg
    crlf
    rts
    ; AYX TR1

; Debug


.ifdef debug_dig
    ldx     #$01 ; get arg 2 ; Get the third param
    lda     save_argv
    ldy     save_argv+1


    BRK_KERNEL XGETARGV
    BRK_KERNEL XWSTR0


.endif
@continue_dig:

    ldx     #$01 ; get arg 2 ; Get the third param
    lda     save_argv
    ldy     save_argv+1
    BRK_KERNEL XGETARGV



    jsr     gethostbyname

    cmp     #$00
    bne     @display

    print   @str_cannot_resolve
    jmp     @exit


@display:

    pha
    sta     savea
    sty     savey
    stx     savex
    lda     TR1
    sta     savetr1
    lda     savea
    pla

    ; Diplay how byte bytes received
    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM
    print #'.'

    lda     savey
    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM
    print #'.'

    lda     savex
    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM
    print #'.'

    lda     savetr1
    ldy     #$00
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM



    crlf
@exit:
    mfree(save_argc)

    rts
@str_cannot_resolve:
    .byte "Can not resolv",$0A,$0D,$00
@str_missing_arg:
    .asciiz "Missing arg"

.endproc
