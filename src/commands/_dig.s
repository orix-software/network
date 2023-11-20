
;debug_dig = 1

.define TYPE_CNAME 5
.define TYPE_A     1

.proc _dig

    XMAINARGS = $2C
    XGETARGV  = $2E

    save_argc := userzp
    save_argv := userzp+2
    savex     := userzp+3
    savey     := userzp+4
    savea     := userzp+5
    savetmp   := userzp+6
    savetmp2  := userzp+7
    dig_ptr1  := userzp+8
    savetmp3  := userzp+10
    dig_ptr1_save :=  userzp+12
    save2y    := userzp+14
    dig_ptr2  :=  userzp+16

    initmainargs save_argv, save_argc, 0

    cpx     #$02 ; One arg ?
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
    adc     #$09            ; skip ttl etc
    tay
    jsr     @display_ip

    crlf
    rts

@print_cname:
    print   @str_in_cname
    print   #' '

    lda     savey
    clc
    adc     #$08
    tay

    iny
    sty     savetmp
    dey
    sty     savetmp2 ; Save position for recursion

    jsr     @display_host_string_dns
    beq     @no_errors
    crlf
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
    bcs     @exit_errors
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

@exit_errors:
    lda     #$01
    rts

@uncompress_str:
    ; uncompress
    sty     savey
    print   #'.'
    ldy     savey

@uncompress:
    iny
    lda     (dig_ptr1),y   ; Get the offset for compression
    iny                    ; Prepare for next byte
    sty     save2y         ; Save the position in tram

    tay

    jsr     @displaystr_chunk

    ; Looking for compression

    ldy     save2y
    lda     (dig_ptr1),y                  ; The length of the string ex : 03,www
    beq     @is_end_of_compression        ; Reached 0 end of the host
    cmp     #$BF                          ; Length is greater than $BF, it's a case in dns protocol (occurs with www.tf1.fr) For instance exit
    bcs     @uncompress
    lda     #$01
    rts

@is_end_of_compression:
    lda     #$01
    rts


; Read str [strdns]

; Y the position
@displaystr_chunk:

    lda     (dig_ptr1_save),y  ; Get length
    sty     savey
    tax

@readchar:
    iny
    lda     (dig_ptr1_save),y
    BRK_KERNEL XWR0

    dex
    bne     @readchar

    iny
    lda     (dig_ptr1_save),y
    beq     @zero_is_after
    sty     savey
    print   #'.'

    cgetc
    ldy     savey
    jmp     @displaystr_chunk ; In that case loop

@zero_is_after:
    lda     #$11
    sta     $bb80
    crlf
    cgetc
    rts

; 22:22:23.940339 IP 192.168.1.77.domain > 192.168.1.168.200: 288 4/8/9 CNAME www.tf1.fr-v1.edgesuite.net., CNAME a1472.b.akamai.net., A 23.192.237.139, A 23.192.237.153 (430)
;         0x0000:  4500 01ca bf94 0000 4011 3549 c0a8 014d  E.......@.5I...M
;         0x0010:  c0a8 01a8 0035 00c8 01b6 6cfc 0120 8180  .....5....l.....
;         0x0020:  0001 0004 0008 0009 0377 7777 0374 6631  .........www.tf1
;         0x0030:  0266 7200 0001 0001 c00c 0005 0001 0000  .fr.............
;         0x0040:  012c 001d 0377 7777 0374 6631 0566 722d  .,...www.tf1.fr-
;         0x0050:  7631 0965 6467 6573 7569 7465 036e 6574  v1.edgesuite.net
;         0x0060:  00c0 2800 0500 0100 0050 3700 1105 6131  ..(......P7...a1
;         0x0070:  3437 3201 6206 616b 616d 6169 c040 c051  472.b.akamai.@.Q
;         0x0080:  0001 0001 0000 0014 0004 17c0 ed8b c051  ...............Q
;         0x0090:  0001 0001 0000 0014 0004 17c0 ed99 c057  ...............W
;         0x00a0:  0002 0001 0000 0b78 0006 036e 3662 c059  .......x...n6b.Y
;         0x00b0:  c057 0002 0001 0000 0b78 0006 036e 3162  .W.......x...n1b
;         0x00c0:  c059 c057 0002 0001 0000 0b78 0006 036e  .Y.W.......x...n
;         0x00d0:  3362 c059 c057 0002 0001 0000 0b78 0006  3b.Y.W.......x..
;         0x00e0:  036e 3562 c059 c057 0002 0001 0000 0b78  .n5b.Y.W.......x
;         0x00f0:  0006 036e 3462 c059 c057 0002 0001 0000  ...n4b.Y.W......
;         0x0100:  0b78 0006 036e 3062 c059 c057 0002 0001  .x...n0b.Y.W....
;         0x0110:  0000 0b78 0006 036e 3262 c059 c057 0002  ...x...n2b.Y.W..
;         0x0120:  0001 0000 0b78 0006 036e 3762 c059 c0e8  .....x...n7b.Y..
;         0x0130:  0001 0001 0000 0b78 0004 58dd 51c0 c0a0  .......x..X.Q...
;         0x0140:  0001 0001 0000 0b78 0004 5c7b edb4 c0fa  .......x..\{....
;         0x0150:  0001 0001 0000 0b78 0004 5c7b eeaf c0b2  .......x..\{....
;         0x0160:  0001 0001 0000 0b78 0004 5043 5a44 c0d6  .......x..PCZD..
;         0x0170:  0001 0001 0000 0b78 0004 5c7b ee85 c0c4  .......x..\{....
;         0x0180:  0001 0001 0000 0b78 0004 5c7b eece c08e  .......x..\{....
;         0x0190:  0001 0001 0000 0b78 0004 5f64 caac c10c  .......x.._d....
;         0x01a0:  0001 0001 0000 0b78 0004 5c7b eec7 c0e8  .......x..\{....
;         0x01b0:  001c 0001 0000 0b78 0010 2600 1480 e800  .......x..&.....
;         0x01c0:  0000 0000 0000 0000 00c0                 ..........


;         .byt  4500 01ca bf94 0000 4011 3549 c0a8 014d  E.......@.5I...M
;         .byt  c0a8 01a8 0035 00c8 01b6 6cfc 0120 8180  .....5....l.....
;         .byt  0001 0004 0008 0009 0377 7777 0374 6631  .........www.tf1
;         .byt  0266 7200 0001 0001 c00c 0005 0001 0000  .fr.............
;         .byt  012c 001d 0377 7777 0374 6631 0566 722d  .,...www.tf1.fr-
;         0x0050:  7631 0965 6467 6573 7569 7465 036e 6574  v1.edgesuite.net
;         0x0060:  00c0 2800 0500 0100 0050 3700 1105 6131  ..(......P7...a1
;         0x0070:  3437 3201 6206 616b 616d 6169 c040 c051  472.b.akamai.@.Q
;         0x0080:  0001 0001 0000 0014 0004 17c0 ed8b c051  ...............Q
;         0x0090:  0001 0001 0000 0014 0004 17c0 ed99 c057  ...............W
;         0x00a0:  0002 0001 0000 0b78 0006 036e 3662 c059  .......x...n6b.Y
;         0x00b0:  c057 0002 0001 0000 0b78 0006 036e 3162  .W.......x...n1b
;         0x00c0:  c059 c057 0002 0001 0000 0b78 0006 036e  .Y.W.......x...n
;         0x00d0:  3362 c059 c057 0002 0001 0000 0b78 0006  3b.Y.W.......x..
;         0x00e0:  036e 3562 c059 c057 0002 0001 0000 0b78  .n5b.Y.W.......x
;         0x00f0:  0006 036e 3462 c059 c057 0002 0001 0000  ...n4b.Y.W......
;         0x0100:  0b78 0006 036e 3062 c059 c057 0002 0001  .x...n0b.Y.W....
;         0x0110:  0000 0b78 0006 036e 3262 c059 c057 0002  ...x...n2b.Y.W..
;         0x0120:  0001 0000 0b78 0006 036e 3762 c059 c0e8  .....x...n7b.Y..
;         0x0130:  0001 0001 0000 0b78 0004 58dd 51c0 c0a0  .......x..X.Q...
;         0x0140:  0001 0001 0000 0b78 0004 5c7b edb4 c0fa  .......x..\{....
;         0x0150:  0001 0001 0000 0b78 0004 5c7b eeaf c0b2  .......x..\{....
;         0x0160:  0001 0001 0000 0b78 0004 5043 5a44 c0d6  .......x..PCZD..
;         0x0170:  0001 0001 0000 0b78 0004 5c7b ee85 c0c4  .......x..\{....
;         0x0180:  0001 0001 0000 0b78 0004 5c7b eece c08e  .......x..\{....
;         0x0190:  0001 0001 0000 0b78 0004 5f64 caac c10c  .......x.._d....
;         0x01a0:  0001 0001 0000 0b78 0004 5c7b eec7 c0e8  .......x..\{....
;         0x01b0:  001c 0001 0000 0b78 0010 2600 1480 e800  .......x..&.....
;         0x01c0:  0000 0000 0000 0000 00c0                 ..........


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
