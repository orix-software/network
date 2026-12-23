; netchk : starts the network (CH395 stack, cable, DHCP) and displays its state
;
; Usage : netchk
;
; It is the FIRST command of the bank and the bank has the autostart token ("AS", see network.s) :
; the kernel launches it when Orix boots, before the shell (kernel : docs/autostart.md).
; !!! It must always return, or else the shell is never started : every wait has a timeout.
;
; The state of the network is managed by the kernel (KERNEL_START_NETWORK, init_network.s) : each
; call does one step, and returns the new state. SOCKET and KERNEL_GET_NETWORK_INFO need
; KERNEL_NETWORK_FULLY_STARTED.
;
; From kernel/develop/tests/functions/network/netchk.s, with these changes :
; - the CH395 is searched here before calling the kernel
; - the state "chip initialized" is managed (it was "Unknown network status !1")
; - it waits for the stack, the cable and the DHCP
; - the state "chip not found" of the kernel is checked again : its test can fail whereas the chip is
;   here (it was "unknown state 255", mostly with the cable disconnected)
; - if the stack does not start, or if the chip does not answer any more, the CH395 is reset once
;   (CH395_RESET_ALL) : the kernel only sends CH395_INIT, and a reset of the Oric keeps its state
; - the cable is checked even if the network was already started
; - the mac address is checked : with an invalid one (FF or 00), nothing goes through the switches
;
; Then it asks the modem connected with the USB / RS232 cable, if there is one (ppp0.s).

.include "telestrat.inc"

.macpack longbranch

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_memory.mac"

.include "ch395.inc"
.include "network.inc"
.include "service.inc"
.include "usb_service.inc"
.include "at.inc"

.import search_chip
.import ch395_get_cmd_status
.import ch395_get_ip_inf
.import ch395_get_mac_adress
.import ch395_get_phy_status
.import ch395_reset_all
.import ch395_set_fun_para
.import ch395_init

.import print_dec8

.import ppp0_update, ppp0_state, ppp0_print_ip

.export _netchk

; Kernel : src/include/network.inc
KERNEL_NETWORK_CALL                   = $01 ; BRK
KERNEL_START_NETWORK                  = $04
KERNEL_NETWORK_STATE_CHIP_INITIALIZED = $01
KERNEL_NETWORK_CABLE_DISCONNECTED     = $02
KERNEL_NETWORK_CABLE_CONNECTED        = $03
KERNEL_NETWORK_FULLY_STARTED          = $04
KERNEL_NETWORK_STARTING_DHCP          = $05
KERNEL_NETWORK_STATE_CHIP_NOT_FOUND   = $FF

NETCHK_CMD_BUSY      = $10  ; CH395_GET_CMD_STATUS : the command is not finished

NETCHK_IP_INF_SIZE   = 20   ; GET_IP_INF : the first 4 bytes are the ip
NETCHK_MAC_SIZE      = 6    ; GET_MAC_ADDR, read in the same buffer

; Timeouts, in 1/10 s
NETCHK_RESET_TIMEOUT = 10   ; 1 s  : the CH395 does not answer for 50 ms after a reset
NETCHK_STACK_TIMEOUT = 10   ; 1 s
NETCHK_CABLE_TIMEOUT = 30   ; 3 s  : the link is down during the negotiation, after the init
NETCHK_CHIP_TIMEOUT  = 10   ; 1 s  : the chip is here, but the kernel does not find it
NETCHK_DHCP_TIMEOUT  = 100  ; 10 s

.proc _netchk
    jsr     netchk_eth0

    ; A HLK-RM04 which is configured starts in transparent mode : leave this mode to ask
    lda     #$01
    jsr     ppp0_update
    lda     ppp0_state
    cmp     #PPP0_UP
    beq     @ppp0_up
    cmp     #PPP0_NO_ANSWER
    bne     @end
    print   str_ppp0_no_answer
@end:
    rts

@ppp0_up:
    print   str_ppp0_started
    jsr     ppp0_print_ip
    crlf
    rts
.endproc

.proc netchk_eth0
    netchk_buf   := userzp     ; 2 bytes : malloc (NETCHK_IP_INF_SIZE)
    netchk_state := userzp + 2 ; 1 byte  : state returned by the kernel
    netchk_cable := userzp + 3 ; 1 byte  : 1/10 s left to wait for the cable
    netchk_dhcp  := userzp + 4 ; 1 byte  : 1/10 s left to wait for the DHCP
    netchk_tmp   := userzp + 5 ; 1 byte
    netchk_chip  := userzp + 6 ; 1 byte  : 1/10 s left for the kernel to find the chip
    netchk_reset := userzp + 7 ; 1 byte  : 1 = the CH395 was reset

    ; Is there a CH395 ?
    jsr     search_chip
    beq     @chip_found
    print   str_chip_not_found
    rts

@chip_found:
    ; Displayed before the checks (stack, cable, DHCP) : they can take some seconds
    print   str_starting_networking

    malloc  #NETCHK_IP_INF_SIZE, netchk_buf
    lda     netchk_buf
    ora     netchk_buf + 1
    bne     @malloc_ok
    print   str_netchk_oom
    rts

@malloc_ok:
    lda     #NETCHK_CABLE_TIMEOUT
    sta     netchk_cable
    lda     #NETCHK_DHCP_TIMEOUT
    sta     netchk_dhcp
    lda     #NETCHK_CHIP_TIMEOUT
    sta     netchk_chip
    lda     #$00
    sta     netchk_reset

@next_step:
    lda     #KERNEL_START_NETWORK
    BRK_TELEMON KERNEL_NETWORK_CALL
    sta     netchk_state

    cmp     #KERNEL_NETWORK_FULLY_STARTED
    beq     @started
    cmp     #KERNEL_NETWORK_STATE_CHIP_INITIALIZED
    beq     @wait_stack
    cmp     #KERNEL_NETWORK_CABLE_DISCONNECTED
    jeq     @wait_cable
    cmp     #KERNEL_NETWORK_CABLE_CONNECTED
    beq     @next_step
    cmp     #KERNEL_NETWORK_STARTING_DHCP
    beq     @go_wait_dhcp
    cmp     #KERNEL_NETWORK_STATE_CHIP_NOT_FOUND
    beq     @chip_not_found

    ; Unexpected state
    print   str_unknown_state
    lda     netchk_state
    jsr     print_dec8
    jmp     @crlf_and_exit

@go_wait_dhcp:
    jmp     @wait_dhcp

@started:
    ; The kernel does not check the cable any more when the network is started
    jsr     ch395_get_phy_status
    cmp     #CH395_PHY_DISCONN
    jeq     @wait_cable

    print   str_started
    jsr     read_ip
    jsr     print_ip

@crlf_and_exit:
    crlf

@exit:
    mfree   (netchk_buf)
    rts

@chip_not_found:
    ; The kernel tests the chip with only one try (and the old ones, at each call) : it fails if the
    ; data port still sends the data of a previous command. Try here, then ask the kernel again
    lda     netchk_chip
    beq     @chip_error
    dec     netchk_chip
    jsr     wait_100ms
    jsr     search_chip
    jmp     @next_step

@chip_error:
    jsr     search_chip
    bne     @no_answer
    jsr     ch395_get_phy_status
    cmp     #CH395_PHY_DISCONN
    jeq     @no_cable

@no_answer:
    lda     netchk_reset
    bne     @still_no_answer
    print   str_chip_no_answer
    jmp     @reset

@still_no_answer:
    print   str_chip_no_answer
    crlf
    jmp     @exit

@wait_stack:
    ; CH395_INIT is sent : wait for the end of the command. 0 : success, $10 : busy, other : error
    lda     #NETCHK_STACK_TIMEOUT
    sta     netchk_tmp

@check_stack:
    jsr     ch395_get_cmd_status
    sta     netchk_state
    cmp     #$00
    beq     @stack_ready
    jsr     wait_100ms
    dec     netchk_tmp
    bne     @check_stack

    lda     netchk_reset
    bne     @already_reset
    print   str_stack_error
    lda     netchk_state
    jsr     print_dec8
    jmp     @reset

@already_reset:
    ; An error code is not always fatal : go on, the cable and the DHCP are checked after
    lda     netchk_state
    cmp     #NETCHK_CMD_BUSY
    bne     @stack_ready
    print   str_stack_error
    lda     netchk_state
    jsr     print_dec8
    jmp     @crlf_and_exit

@stack_ready:
    jmp     @next_step

@reset:
    ; Once. Then the same commands as the kernel (init_network.s) : it keeps its own state, so it
    ; does not send them again
    print   str_reset
    inc     netchk_reset
    lda     #NETCHK_CHIP_TIMEOUT
    sta     netchk_chip
    lda     #NETCHK_CABLE_TIMEOUT       ; The link is negotiated again
    sta     netchk_cable
    lda     #NETCHK_RESET_TIMEOUT
    sta     netchk_tmp
    jsr     ch395_reset_all

@wait_reset:
    jsr     wait_100ms
    jsr     search_chip
    beq     @reset_done
    dec     netchk_tmp
    bne     @wait_reset
    jmp     @still_no_answer

@reset_done:
    lda     #CH395_FUN_PARA_FLAG_SOCKET_CLOSE
    jsr     ch395_set_fun_para
    jsr     ch395_init
    jmp     @wait_stack

@wait_cable:
    lda     netchk_cable
    beq     @no_cable
    dec     netchk_cable
    jsr     wait_100ms
    jmp     @next_step

@no_cable:
    print   str_cable_disconnected
    jmp     @exit

@wait_dhcp:
    ; Don't call the kernel while the CH395 has no ip : each call enables the DHCP again
    print   str_starting_dhcp

    ; No answer is possible with an invalid mac address : don't wait for the timeout.
    ; Read twice : the first one can be wrong if the CH395 is still busy
    jsr     check_mac
    bcc     @check_dhcp
    jsr     wait_100ms
    jsr     check_mac
    bcc     @check_dhcp
    print   str_bad_mac
    jmp     @exit

@check_dhcp:
    jsr     read_ip
    ldy     #$00
    lda     (netchk_buf),y ; Same test as the kernel : first byte of the ip
    bne     @dhcp_ok
    lda     netchk_dhcp
    beq     @no_dhcp
    dec     netchk_dhcp
    jsr     wait_100ms
    jmp     @check_dhcp

@dhcp_ok:
    jmp     @next_step     ; The kernel sets KERNEL_NETWORK_FULLY_STARTED

@no_dhcp:
    print   str_no_dhcp
    jmp     @exit

read_ip:
    lda     netchk_buf
    ldx     netchk_buf + 1
    jmp     ch395_get_ip_inf

check_mac:
    ; Returns C = 1 if the 6 bytes of the mac address are all $FF or all $00, else C = 0
    lda     netchk_buf
    ldx     netchk_buf + 1
    jsr     ch395_get_mac_adress
    ldy     #$00
    lda     (netchk_buf),y
    beq     @next_mac_byte
    cmp     #$FF
    bne     @mac_ok

@next_mac_byte:
    iny
    cpy     #NETCHK_MAC_SIZE
    beq     @mac_invalid   ; C = 1 (Y = NETCHK_MAC_SIZE)
    cmp     (netchk_buf),y
    beq     @next_mac_byte

@mac_ok:
    clc

@mac_invalid:
    rts

print_ip:
    ; Displays the ip (first 4 bytes of netchk_buf)
    lda     #$00
    sta     netchk_tmp

@next_byte:
    ldy     netchk_tmp
    lda     (netchk_buf),y
    jsr     print_dec8
    inc     netchk_tmp
    lda     netchk_tmp
    cmp     #$04
    beq     @out
    print   #'.'
    jmp     @next_byte

@out:
    rts

wait_100ms:
    ; Software loop (1 MHz) : it ends even if the IRQ (timers of the kernel) are disabled
    ldy     #78
    ldx     #$00

@loop:
    dex
    bne     @loop ; 256 * 5 cycles
    dey
    bne     @loop
    rts
.endproc

str_starting_networking:
    .byte "Starting Networking ...", $0D, $0A, 0

str_chip_not_found:
    .byte "Network: chip not found", $0D, $0A, 0

str_chip_no_answer:
    .asciiz "Network: no answer from the chip"

str_reset:
    .byte ", reset", $0D, $0A, 0

str_netchk_oom:
    .byte "Network: out of memory", $0D, $0A, 0

str_unknown_state:
    .asciiz "Network: unknown state "

str_stack_error:
    .asciiz "Network: stack error "

str_cable_disconnected:
    .byte "Network: cable disconnected", $0D, $0A, 0

str_starting_dhcp:
    .byte "Network: starting dhcp", $0D, $0A, 0

str_bad_mac:
    .byte "Network: bad mac address, use setmac", $0D, $0A, 0

str_no_dhcp:
    .byte "Network: no answer from dhcp", $0D, $0A, 0

str_ppp0_no_answer:
    .byte "Network: ppp0, no answer", $0D, $0A, 0

str_ppp0_started:
    .asciiz "Network: ppp0 up, ip "

str_started:
    .asciiz "Network: started, ip "
