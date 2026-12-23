; ifcfg : displays the network interfaces (like ifconfig under Linux)
;
; Usage : ifcfg
;         ifcfg ppp0 up [speed]    asks the modem again (ppp0.s)
;
; eth0: link up 100M full
;   ether 84:c2:e4:01:02:03
;   inet  192.168.1.10
;   mask  255.255.255.0
;   gw    192.168.1.1
;   dns   192.168.1.1
;   dns   8.8.8.8            (only if the second DNS is not 0.0.0.0)
;
; eth0 : everything is read in the CH395 (ch395lib) : the values are the ones set by the DHCP (netchk).
; ppp0 : what is kept in the bank, after the last question to the modem.

.include "telestrat.inc"

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_memory.mac"

.include "ch395.inc"
.include "network.inc"
.include "service.inc"
.include "usb_service.inc"
.include "at.inc"

.import search_chip
.import ch395_get_phy_status
.import ch395_get_mac_adress
.import ch395_get_ip_inf

.import print_dec8

.import ppp0_update, ppp0_display, ppp0_state, ppp0_speed
.import parse_speed, skip_spaces

.export _ifcfg
.export str_ether, str_inet, str_mask, str_gw, str_dns ; ppp0.s

IFCFG_MAC         = 0                  ; 6 bytes : mac address
IFCFG_IP_INF      = 6                  ; 20 bytes : GET_IP_INF (network order)
IFCFG_IP          = IFCFG_IP_INF + 0
IFCFG_GATEWAY     = IFCFG_IP_INF + 4
IFCFG_MASK        = IFCFG_IP_INF + 8
IFCFG_DNS1        = IFCFG_IP_INF + 12
IFCFG_DNS2        = IFCFG_IP_INF + 16
IFCFG_BUFFER_SIZE = IFCFG_IP_INF + 20

.proc _ifcfg
    sta     at_cmdline
    sty     at_cmdline + 1

    ldy     #$00
@skip_name:
    lda     (at_cmdline),y
    beq     @display
    cmp     #' '
    beq     @check_args
    iny
    bne     @skip_name

@check_args:
    jsr     skip_spaces
    cmp     #$00
    beq     @display
    jmp     ifcfg_ppp0

@display:
    jsr     display_eth0
    jmp     ppp0_display
.endproc

.proc display_eth0
    ifcfg_buf   := userzp     ; 2 bytes : malloc (IFCFG_BUFFER_SIZE)
    ifcfg_ptr   := userzp + 2 ; 2 bytes : ptr used by print_ip
    ifcfg_index := userzp + 4 ; 1 byte
    ifcfg_phy   := userzp + 5 ; 1 byte  : PHY status

    ; Is there a CH395 ?
    jsr     search_chip
    cmp     #CH395_DETECTED
    beq     @card_detected
    ; Not an error if there is another interface
    lda     ppp0_state
    bne     @no_card_out
    print   str_no_card
@no_card_out:
    rts

@card_detected:
    malloc  #IFCFG_BUFFER_SIZE, ifcfg_buf
    lda     ifcfg_buf
    ora     ifcfg_buf + 1
    bne     @malloc_ok
    print   str_ifcfg_oom
    rts

@malloc_ok:
    ; Read everything before displaying : RES is modified by ch395lib and by the kernel
    jsr     ch395_get_phy_status
    sta     ifcfg_phy

    lda     ifcfg_buf
    ldx     ifcfg_buf + 1
    jsr     ch395_get_mac_adress

    clc
    lda     ifcfg_buf
    adc     #IFCFG_IP_INF
    pha
    lda     ifcfg_buf + 1
    adc     #$00
    tax
    pla
    jsr     ch395_get_ip_inf

    ; eth0: link ...
    print   str_eth0
    jsr     print_link
    crlf

    ; ether xx:xx:xx:xx:xx:xx
    print   str_ether
    lda     #$00
    sta     ifcfg_index

@next_mac_byte:
    lda     ifcfg_index
    clc
    adc     #IFCFG_MAC
    tay
    lda     (ifcfg_buf),y
    jsr     print_hex8
    inc     ifcfg_index
    lda     ifcfg_index
    cmp     #$06
    beq     @mac_done
    print   #':'
    jmp     @next_mac_byte

@mac_done:
    crlf

    print   str_inet
    lda     #IFCFG_IP
    jsr     print_ip_line

    print   str_mask
    lda     #IFCFG_MASK
    jsr     print_ip_line

    print   str_gw
    lda     #IFCFG_GATEWAY
    jsr     print_ip_line

    print   str_dns
    lda     #IFCFG_DNS1
    jsr     print_ip_line

    ; Second DNS only if it is set
    ldy     #IFCFG_DNS2
    lda     (ifcfg_buf),y
    iny
    ora     (ifcfg_buf),y
    iny
    ora     (ifcfg_buf),y
    iny
    ora     (ifcfg_buf),y
    beq     @free

    print   str_dns
    lda     #IFCFG_DNS2
    jsr     print_ip_line

@free:
    mfree   (ifcfg_buf)
    rts

print_link:
    ; Displays the PHY status (ifcfg_phy)
    lda     ifcfg_phy
    cmp     #CH395_PHY_10M_FLL
    beq     @10m_full
    cmp     #CH395_PHY_10M_HALF
    beq     @10m_half
    cmp     #CH395_PHY_100M_FLL
    beq     @100m_full
    cmp     #CH395_PHY_100M_HALF
    beq     @100m_half
    print   str_link_down   ; CH395_PHY_DISCONN or unknown status
    rts

@10m_full:
    print   str_link_10m_full
    rts

@10m_half:
    print   str_link_10m_half
    rts

@100m_full:
    print   str_link_100m_full
    rts

@100m_half:
    print   str_link_100m_half
    rts

print_ip_line:
    ; A : offset of the ip (4 bytes, network order) in the buffer. Displays "a.b.c.d" and a new line
    clc
    adc     ifcfg_buf
    sta     ifcfg_ptr
    lda     ifcfg_buf + 1
    adc     #$00
    sta     ifcfg_ptr + 1

    lda     #$00
    sta     ifcfg_index

@next_byte:
    ldy     ifcfg_index
    lda     (ifcfg_ptr),y
    jsr     print_dec8
    inc     ifcfg_index
    lda     ifcfg_index
    cmp     #$04
    beq     @out
    print   #'.'
    jmp     @next_byte

@out:
    crlf
    rts

print_hex8:
    ; Displays A in hexadecimal (2 lowercase digits)
    pha
    lsr
    lsr
    lsr
    lsr
    jsr     print_nibble
    pla
    and     #$0F

print_nibble:
    cmp     #10
    bcc     @digit
    adc     #'a' - 10 - 1 ; C = 1
    bne     @out          ; Always

@digit:
    adc     #'0'          ; C = 0

@out:
    BRK_TELEMON XWR0
    rts
.endproc

; Y = position of the arguments in the command line
.proc ifcfg_ppp0
    ldx     #$00
@compare:
    lda     str_ppp0_arg,x
    beq     @same
    cmp     (at_cmdline),y
    bne     @usage
    inx
    iny
    bne     @compare

@same:
    lda     (at_cmdline),y
    beq     @update
    cmp     #' '
    bne     @usage
    jsr     skip_spaces
    cmp     #$00
    beq     @update
    jsr     parse_speed
    bcs     @usage
    jsr     skip_spaces
    cmp     #$00
    bne     @usage

    ldx     #$03
@copy_speed:
    lda     at_speed,x
    sta     ppp0_speed,x
    dex
    bpl     @copy_speed

@update:
    lda     #$01                    ; Leave the transparent mode if needed
    jsr     ppp0_update
    cmp     #AT_ERR_ROM
    beq     @rom
    cmp     #AT_ERR_NO_MEMORY
    beq     @no_memory
    cmp     #SERVICE_OK
    beq     @display
    cmp     #AT_ERR_NO_ANSWER
    beq     @display
    cmp     #AT_ERR_NO_SERVICE
    beq     @no_service
    cmp     #SERIAL_ERR_NO_DEVICE
    beq     @no_device
    cmp     #SERIAL_ERR_NOT_SUPPORTED
    beq     @not_supported
    pha
    print   str_usb_error
    pla
    jsr     display_eth0::print_hex8
    crlf
    rts

@display:
    jmp     ppp0_display
@no_service:
    print   str_no_service
    rts
@no_device:
    print   str_no_device
    rts

@not_supported:
    print   str_not_supported
    rts
@rom:
    print   str_rom
    rts
@no_memory:
    print   str_ifcfg_oom
    rts
@usage:
    print   str_ifcfg_usage
    rts
.endproc

str_no_card:
    .byte "ifcfg: no network card (CH395)", $0D, $0A, 0

str_ifcfg_usage:
    .byte "usage: ifcfg [ppp0 up [speed]]", $0D, $0A, 0

str_ppp0_arg:
    .asciiz "ppp0 up"

str_usb_error:
    .asciiz "ppp0: USB error "

str_no_service:
    .byte "ppp0: bank usbcore not found", $0D, $0A, 0

str_no_device:
    .byte "ppp0: no USB device", $0D, $0A, 0

str_not_supported:
    .byte "ppp0: not a PL2303 cable", $0D, $0A, 0

str_rom:
    .byte "ppp0: the bank network must be in RAM", $0D, $0A, 0

str_ifcfg_oom:
    .byte "ifcfg: out of memory", $0D, $0A, 0

str_eth0:
    .asciiz "eth0: "

str_link_down:
    .asciiz "link down"

str_link_10m_full:
    .asciiz "link up 10M full"

str_link_10m_half:
    .asciiz "link up 10M half"

str_link_100m_full:
    .asciiz "link up 100M full"

str_link_100m_half:
    .asciiz "link up 100M half"

str_ether:
    .asciiz "  ether "

str_inet:
    .asciiz "  inet  "

str_mask:
    .asciiz "  mask  "

str_gw:
    .asciiz "  gw    "

str_dns:
    .asciiz "  dns   "
