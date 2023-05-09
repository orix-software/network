
;debug_dig = 1

.define TYPE_CNAME 5
.define TYPE_A     1

.proc _dig

    XMAINARGS = $2C
    XGETARGV  = $2E

    save_argc := userzp
    save_argv := userzp+2
    savex     := userzp+3
    savey     :=  userzp+4
    savea     :=  userzp+5
    savetmp   :=  userzp+6
    savetmp2  :=  userzp+7
    dig_ptr1  :=  userzp+8
    savetmp3  :=  userzp+10
    dig_ptr1_save :=  userzp+12


    initmainargs save_argv, save_argc, 0

    cpx     #02 ; One arg ?
    beq     @continue_dig
    print   @str_missing_arg
    crlf
    rts

.ifdef debug_dig
    ldx     #$01 ; get arg 2 ; Get the third param
    lda     save_argv
    ldy     save_argv+1

    BRK_KERNEL XGETARGV
    BRK_KERNEL XWSTR0

.endif

@continue_dig:

    getmainarg #1, (save_argv)

    jsr     dns_resolv_host
    cmp     #$00
    bne     @display

    print   @str_cannot_resolve
    jmp     @exit


@display:
    sta     dig_ptr1
    sta     dig_ptr1_save
    sty     dig_ptr1+1
    sty     dig_ptr1_save+1

    ; 07 65 - 'example' has length 7, e
    ; 78 61 - x, a
    ; 6D 70 - m, p
    ; 6C 65 - l, e
    ; 03 63 - 'com' has length 3, c
    ; 6F 6D - o, m
    ; 00    - zero byte to end the QNAME
    ; 00 01 - QTYPE
    ; 00 01 - QCLASS

    ; Read the query question (host) until we found 0
    ldy     #11       ; First byte of the asked host, 11 in order to have a right loop with 12 (cf iny)

    lda     #$08
    sta     savetmp3

@recurse_cname:

@read_query_host_answer:

    iny
    sty     savetmp   ; For comparison in @display_host_string_dns
    dey
    jsr     @display_host_string_dns

    print   #'.'
    print   #' '
    ; Add 8 bytes of the offset to read the type
    ; C0 0C - NAME
    ; 00 01 - TYPE <- Type
    ; 00 01 - CLASS
    ; 00 00
    ; 18 4C - TTL
    ; 00 04 - RDLENGTH = 4 bytes
    ; 5D B8
    ; D8 22 - RDDATA
    tya
    clc
    adc     savetmp3 ; For shift the offset, for the first execution, it's 8 and it will 4 for the full resolution
    tay

    sty     savey
    lda     (dig_ptr1),y    ; Get type
    cmp     #TYPE_CNAME
    beq     @print_cname
    cmp     #TYPE_A
    beq     @print_a
    ; Unknown
    print   @str_unknown
    rts

@print_a:
    print   @str_in_a
    print   #' '
    lda     savey
    clc
    adc     #09 ; skip ttl etc
    tay
    jsr     @display_ip

    crlf
    rts

@print_cname:
    print   @str_in_cname
    print   #' '


    lda     savey
    clc
    adc     #08
    tay

    iny
    sty     savetmp
    dey
    sty     savetmp2 ; Save position for recursion


    ; sty     savey

    ; lda     (dig_ptr1),y
    ; ldy     #$00
    ; print_int ,2,2

    ; print   #','

    ; ldy     savey
    ; iny
    ; lda     (dig_ptr1),y
    ; ldy     #$00
    ; print_int ,2,2

    


    ; cgetc
    ; ldy     savey
    jsr     @display_host_string_dns
    beq     @no_errors
    print   @str_panic_dns
    crlf
    rts

@no_errors:

    crlf

    ldy     #$04
    sty     savetmp3

    lda     savetmp2
    clc
    adc     dig_ptr1
    bcc     @skip_add
    inc     dig_ptr1+1
 @skip_add:
    sta     dig_ptr1

    ldy     #$00
    jmp     @recurse_cname

    rts

@display_ip:
    lda     (dig_ptr1),y
    iny
    sty     savey
    ldy     #$00
    print_int ,2,2
    print   #'.'

    ldy     savey
    lda     (dig_ptr1),y
    iny
    sty     savey
    ldy     #$00
    print_int ,2,2
    print   #'.'

    ldy     savey
    lda     (dig_ptr1),y
    iny
    sty     savey
    ldy     #$00
    print_int ,2,2
    print   #'.'

    ldy     savey
    lda     (dig_ptr1),y
    iny
    sty     savey
    ldy     #$00
    print_int ,2,2

    rts

; Display dns string [Length][String][Length]... 0

@display_host_string_dns:
    iny

    lda     (dig_ptr1),y                  ; The length of the string ex : 03,www
    beq     @exit_display_host_string_dns ; Reached 0 end of the host
    cmp     #$BF                          ; Length is greater than $BF, it's a case in dns protocol (occurs with www.tf1.fr) For instance exit
    bcs     @exit_with_error_string
    cpy     savetmp
    beq     @do_not_display_dot
    sty     savey
    sta     savea
    print   #'.'
    ldy     savey
    lda     savea

@do_not_display_dot:
    tax     ; X contains the length of the string [Length]MYSTR

    ; Loops and display until the length is reached
@L500:
    iny
    lda     (dig_ptr1),y

    BRK_KERNEL XWR0
;@go:
    dex
    bne     @L500
    beq     @display_host_string_dns
@exit_display_host_string_dns:
    lda     #$00
    rts
@exit_with_error_string:
    lda     #$01
    rts

@exit:
    mfree(dig_ptr1)

    rts
@str_cannot_resolve:
    .byte "Can not resolv",$0A,$0D,$00
@str_missing_arg:
    .asciiz "Missing arg"
@str_in_cname:
    .asciiz "IN CNAME"
@str_in_a:
    .asciiz "IN A"
@str_unknown:
    .asciiz "unknown"
@str_panic_dns:
    .asciiz "Panic ! this case is not managed in resolver"

.endproc
