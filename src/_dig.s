; dig : resolve a host name with netdblib (gethostbyname), or with the modem (ppp0_dns.s)
;
; Usage : dig [-i eth0|ppp0] host
;
; Returns A = 0 if the name is resolved, 1 if not.
;
; Without -i : eth0, or else ppp0 if the network is not started on eth0.
;
; Displays the CNAME (if the name of the A record is not the host asked), the A record, and the
; DNS server used. The DNS compression is handled by netdblib.
;
; gethostbyname_r writes the results into a buffer allocated here (malloc), not into the
; static variables of netdblib (netdb_h_addr...).

.include "telestrat.inc"

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_mainargs.mac"
.include "SDK_memory.mac"

.include "network.inc"
.include "netdb.inc"
.include "ch395.inc"
.include "socket.inc"
.include "service.inc"
.include "usb_service.inc"
.include "at.inc"

.import gethostbyname_r

.import print_dec8

.import ppp0_resolve, ppp0_dns_server, ppp0_not_restored, ppp0_state

; Interface asked
DIG_AUTO = 0
DIG_ETH0 = 1
DIG_PPP0 = 2

.export _dig

.proc _dig
    dig_argv  := userzp     ; 2 bytes
    dig_argc  := userzp + 2 ; 1 byte
    dig_host  := userzp + 3 ; 2 bytes
    dig_error := userzp + 5 ; 1 byte
    dig_ip    := userzp + 6 ; 2 bytes : ptr to the ip to display
    dig_index := userzp + 8 ; 1 byte
    dig_res   := userzp + 9 ; 2 bytes : result of gethostbyname_r (malloc, NETDB_RESULT_SIZE bytes)
    dig_name  := userzp + 11 ; 2 bytes : dig_res + NETDB_RESULT_NAME

    dig_if    := userzp + 13 ; 1 byte  : DIG_xxx

    initmainargs dig_argv, dig_argc, 0

    lda     #DIG_AUTO
    sta     dig_if
    lda     dig_argc
    cmp     #$02 ; One arg ?
    beq     @continue_dig
    cmp     #$04
    beq     @check_option
@usage:
    print   str_dig_usage
    lda     #$01
    rts

@check_option:
    getmainarg #1, (dig_argv)
    sta     dig_host
    sty     dig_host + 1
    ldx     #(str_option - dig_args)
    jsr     compare_arg
    bne     @usage
    getmainarg #2, (dig_argv)
    sta     dig_host
    sty     dig_host + 1
    inc     dig_if ; DIG_ETH0
    ldx     #(str_if_eth0 - dig_args)
    jsr     compare_arg
    beq     @interface_ok
    inc     dig_if ; DIG_PPP0
    ldx     #(str_if_ppp0 - dig_args)
    jsr     compare_arg
    bne     @usage
@interface_ok:
    getmainarg #3, (dig_argv)
    jmp     @host

@continue_dig:
    getmainarg #1, (dig_argv)
@host:
    sta     dig_host
    sty     dig_host + 1

    lda     dig_if
    cmp     #DIG_PPP0
    bne     @alloc
    lda     ppp0_state
    cmp     #PPP0_UP
    beq     @alloc
    print   str_ppp0_down
    lda     #$01
    rts

@alloc:

    malloc  #NETDB_RESULT_SIZE, dig_res
    lda     dig_res
    ora     dig_res + 1
    bne     @malloc_ok
    print   str_oom
    lda     #$01
    rts

@malloc_ok:
    clc
    lda     dig_res
    adc     #NETDB_RESULT_NAME
    sta     dig_name
    lda     dig_res + 1
    adc     #$00
    sta     dig_name + 1

    lda     dig_if
    cmp     #DIG_PPP0
    beq     @ppp0

    ; A/X : ptr to the name, RESB : ptr to the result
    lda     dig_res
    sta     RESB
    lda     dig_res + 1
    sta     RESB + 1
    lda     dig_host
    ldx     dig_host + 1
    jsr     gethostbyname_r
    cmp     #$00
    beq     @eth0_error
    jmp     @resolved

@eth0_error:
    ; A = 0 : X contains the error (NETDB_xxx in netdb.inc, or a socket error)
    stx     dig_error
    ; No network on eth0. EHOSTUNREACH : without CH395, the kernel opens the socket after some calls
    cpx     #ENETDOWN
    beq     @try_ppp0
    cpx     #EHOSTUNREACH
    bne     @error
@try_ppp0:
    lda     dig_if
    bne     @error ; eth0 was asked
    lda     ppp0_state
    cmp     #PPP0_UP
    bne     @error
    lda     #DIG_PPP0
    sta     dig_if

@ppp0:
    lda     dig_res
    sta     RESB
    lda     dig_res + 1
    sta     RESB + 1
    lda     dig_host
    ldx     dig_host + 1
    jsr     ppp0_resolve
    sta     dig_error
    lda     ppp0_not_restored
    beq     @restored
    print   str_not_restored
@restored:
    lda     dig_error
    beq     @resolved

@error:
    print   str_cannot_resolve
    jsr     print_host
    print   str_error_begin
    lda     dig_error
    jsr     print_dec8
    print   #')'
    crlf
    lda     #$01
    sta     dig_error
    jmp     free_result

@resolved:
    lda     #$00
    sta     dig_error
    print   str_answer_section

    ; Is the name of the A record the host asked ?
    ldy     #$00

@compare:
    lda     (dig_host),y
    cmp     (dig_name),y
    bne     @cname
    cmp     #$00
    beq     @display_a
    iny
    bne     @compare

@cname:
    ; host.  IN CNAME name.
    jsr     print_host
    print   str_in_cname
    jsr     print_name
    print   #'.'
    crlf

@display_a:
    ; name.  IN A ip
    jsr     print_name
    print   str_in_a
    lda     #NETDB_RESULT_ADDR
    jsr     print_ip
    crlf

    ; ;; SERVER: ip
    print   str_server
    lda     dig_if
    cmp     #DIG_PPP0
    beq     @ppp0_server
    lda     #NETDB_RESULT_DNS
    jsr     print_ip
    jmp     @end_of_server
@ppp0_server:
    print   ppp0_dns_server
    print   str_by_ppp0
@end_of_server:
    crlf

free_result:
    mfree   (dig_res)
    lda     dig_error
    rts

compare_arg:
    ; X = offset in dig_args. Returns Z = 1 if the argument (dig_host) is the same
    ldy     #$00
@compare_char:
    lda     dig_args,x
    cmp     (dig_host),y
    bne     @compared
    inx
    iny
    cmp     #$00
    bne     @compare_char
@compared:
    rts

print_name:
    lda     dig_name
    ldy     dig_name + 1
    BRK_TELEMON XWSTR0
    rts

print_host:
    lda     dig_host
    ldy     dig_host + 1
    BRK_TELEMON XWSTR0
    rts

print_ip:
    ; A : offset of the ip in the result (4 bytes, network order)
    clc
    adc     dig_res
    sta     dig_ip
    lda     dig_res + 1
    adc     #$00
    sta     dig_ip + 1
    lda     #$00
    sta     dig_index

@next_byte:
    ldy     dig_index
    lda     (dig_ip),y
    jsr     print_dec8
    inc     dig_index
    lda     dig_index
    cmp     #$04
    beq     @out
    print   #'.'
    jmp     @next_byte

@out:
    rts
.endproc

str_oom:
    .byte "dig: out of memory", $0D, $0A, 0

str_dig_usage:
    .byte "usage: dig [-i eth0|ppp0] host", $0D, $0A, 0

dig_args:
str_option:
    .asciiz "-i"
str_if_eth0:
    .asciiz "eth0"
str_if_ppp0:
    .asciiz "ppp0"

str_ppp0_down:
    .byte "dig: ppp0 is not up, use ifcfg ppp0 up", $0D, $0A, 0

str_not_restored:
    .byte "dig: the settings of the modem are not restored, switch it off and on", $0D, $0A, 0

str_by_ppp0:
    .asciiz " (ppp0)"

str_cannot_resolve:
    .asciiz "dig: can not resolve "

str_error_begin:
    .asciiz " (error "

str_answer_section:
    .byte ";; ANSWER SECTION:", $0D, $0A, 0

str_in_cname:
    .asciiz ".  IN CNAME "

str_in_a:
    .asciiz ".  IN A "

str_server:
    .asciiz ";; SERVER: "
