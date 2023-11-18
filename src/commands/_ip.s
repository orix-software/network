.proc _ip

    ip_main_argsv := userzp ; 2 bytes
    ip_main_argsc := userzp+2

    ip_main_ptr1 := userzp+4


    XMAINARGS = $2C
    XGETARGV = $2E

    lda     #$00 ; return args with cut
    BRK_KERNEL XMAINARGS
    sta     ip_main_argsv
    sty     ip_main_argsv+1

    stx     ip_main_argsc


    ldx     #$01 ; get arg 2 ; Get the third param
    lda     ip_main_argsv
    ldy     ip_main_argsv+1

    BRK_KERNEL XGETARGV

    sta     ip_main_ptr1
    sty     ip_main_ptr1+1

    ; get param check @arg_route
    ldy     #$00

@loop_arg_route:
    lda     (ip_main_ptr1),y
    cmp     @arg_route,y
    bne     @error
    iny
    cpy     #02
    bne     @loop_arg_route

    rts

@error:
    rts

@arg_route:
    .asciiz "route"
.endproc
