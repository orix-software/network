; ip : network configuration (like the ip command under Linux)
;
; Usage : ip route [show]
;
; default via 192.168.1.1 dev eth0
; 192.168.1.0/24 dev eth0
;
; The CH395 has one interface (eth0) and one gateway. It has no routing table : the two routes are
; built from GET_IP_INF (ip, netmask, gateway), the values set by the DHCP (netchk).
;
; ROM : nothing is written into the bank, the data are in a malloc and in userzp.

.include "telestrat.inc"

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_memory.mac"
.include "SDK_mainargs.mac"

.include "ch395.inc"
.include "network.inc"

.import search_chip
.import ch395_get_ip_inf

.import print_dec8

.export _ip

; GET_IP_INF (network order)
IP_INF_IP      = 0
IP_INF_GATEWAY = 4
IP_INF_MASK    = 8
IP_INF_SIZE    = 20

.proc _ip
    ip_argv   := userzp     ; 2 bytes
    ip_argc   := userzp + 2 ; 1 byte
    ip_arg    := userzp + 3 ; 2 bytes : ptr to the arg to compare
    ip_buf    := userzp + 5 ; 2 bytes : malloc (IP_INF_SIZE)
    ip_index  := userzp + 7 ; 1 byte
    ip_prefix := userzp + 8 ; 1 byte  : number of bits set in the netmask

    initmainargs ip_argv, ip_argc, 0

    lda     ip_argc
    cmp     #$02
    beq     @check_route
    cmp     #$03
    beq     @check_show

@usage:
    print   str_ip_usage
    rts

@check_show:
    getmainarg #2, (ip_argv)
    sta     ip_arg
    sty     ip_arg + 1

    ldy     #$00

@compare_show:
    lda     (ip_arg),y
    cmp     str_show,y
    bne     @usage
    iny
    cmp     #$00
    bne     @compare_show

@check_route:
    getmainarg #1, (ip_argv)
    sta     ip_arg
    sty     ip_arg + 1

    ldy     #$00

@compare_route:
    lda     (ip_arg),y
    cmp     str_route,y
    bne     @usage
    iny
    cmp     #$00
    bne     @compare_route

    ; Is there a CH395 ?
    jsr     search_chip
    cmp     #CH395_DETECTED
    beq     @card_detected
    print   str_ip_no_card
    rts

@card_detected:
    malloc  #IP_INF_SIZE, ip_buf
    lda     ip_buf
    ora     ip_buf + 1
    bne     @malloc_ok
    print   str_ip_oom
    rts

@malloc_ok:
    lda     ip_buf
    ldx     ip_buf + 1
    jsr     ch395_get_ip_inf

    ; No ip : there is no route
    ldy     #IP_INF_IP
    jsr     is_null
    bne     @display_default
    print   str_ip_not_started
    jmp     @free

@display_default:
    ; No default route without gateway
    ldy     #IP_INF_GATEWAY
    jsr     is_null
    beq     @display_network

    print   str_default_via
    lda     #IP_INF_GATEWAY
    jsr     print_ip
    print   str_dev_eth0

@display_network:
    ; Network address = ip AND netmask, stored over the ip. Counts the bits of the netmask
    lda     #$00
    sta     ip_prefix
    sta     ip_index

@next_byte:
    lda     ip_index
    clc
    adc     #IP_INF_MASK
    tay
    lda     (ip_buf),y
    pha

@count_bits:
    asl
    bcc     @no_inc     ; Z is the one of asl : A = 0 when there are no more bits
    inc     ip_prefix
    cmp     #$00        ; inc modified Z

@no_inc:
    bne     @count_bits

    pla
    ldy     ip_index    ; IP_INF_IP = 0
    and     (ip_buf),y
    sta     (ip_buf),y
    inc     ip_index
    lda     ip_index
    cmp     #$04
    bne     @next_byte

    lda     #IP_INF_IP
    jsr     print_ip
    print   #'/'
    lda     ip_prefix
    jsr     print_dec8
    print   str_dev_eth0

@free:
    mfree   (ip_buf)
    rts

is_null:
    ; Y : offset of an address in the buffer. Returns Z = 1 if it is 0.0.0.0
    lda     (ip_buf),y
    iny
    ora     (ip_buf),y
    iny
    ora     (ip_buf),y
    iny
    ora     (ip_buf),y
    rts

print_ip:
    ; A : offset of the address in the buffer (multiple of 4)
    sta     ip_index

@next:
    ldy     ip_index
    lda     (ip_buf),y
    jsr     print_dec8
    inc     ip_index
    lda     ip_index
    and     #$03        ; End of the 4 bytes ?
    beq     @out
    print   #'.'
    jmp     @next

@out:
    rts
.endproc

.assert IP_INF_IP = 0 .and (IP_INF_GATEWAY & 3) = 0, error, "ip : print_ip needs offsets which are multiple of 4"

str_route:
    .asciiz "route"

str_show:
    .asciiz "show"

str_default_via:
    .asciiz "default via "

str_dev_eth0:
    .byte " dev eth0", $0D, $0A, 0

str_ip_usage:
    .byte "usage: ip route [show]", $0D, $0A, 0

str_ip_no_card:
    .byte "ip: no network card (CH395)", $0D, $0A, 0

str_ip_not_started:
    .byte "ip: no route, network is not started", $0D, $0A, 0

str_ip_oom:
    .byte "ip: out of memory", $0D, $0A, 0
