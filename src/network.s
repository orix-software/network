.import ch395_check_exist
.import ch395_get_ic_ver
.import ch395_get_phy_status
.import ch395_init
.import ch395_get_cmd_status
.import ch395_reset_all
.import ch395_dhcp_enable
.import ch395_get_glob_int_status
.import ch395_get_ip_inf
.import ch395_get_mac_adress
.import ch395_set_proto_type_sn
.import ch395_set_ip_addr_sn
.import ch395_set_sour_port_sn
.import ch395_set_des_port_sn
.import ch395_open_socket_sn
.import ch395_tcp_connect_sn
.import ch395_tcp_listen_sn
.import ch395_write_send_buf_sn
.import ch395_get_recv_len_sn
.import ch395_read_recv_buf_sn
.import ch395_close_socket_sn
.import ch395_clear_recv_buf_sn
.import ch395_get_dhcp_status
.import ch395_get_remot_ipp_sn
.import ch395_set_fun_para
.import ch395_tcp_disconnect_sn
.import ch395_set_ipraw_pro_sn
.import ch395_get_int_status_sn
.import ch395_get_socket_status_sn

.import _dig
.import _ping
.import _ifcfg
.import _ip
.import _netchk
.import _setmac
.import _at
.export version

; Zero page of the libraries (segment ZEROPAGE, netdblib 2027.2 : 10 bytes). rom.cfg starts it at
; __ZPSTART__ (weak symbol, $00 by default : RES...). The commands use userzp ($80) to userzp + 35
; (ping, print_dec8) : the libraries get the bytes after.
.export __ZPSTART__ : absolute = $A4

; ch395.inc must be included before socket.inc (socketlib : SOCK_xxx = CH395_PROTO_TYPE_xxx)
.include "ch395.inc"
.include "socket.inc"

.import network_start

.include "macros/rom_cmd.mac"

.include   "SDK.mac"
.include   "types.mac"


.include   "telestrat.inc"
.include   "fcntl.inc"
.include   "cpu.mac"
.include   "errno.inc"              ; from cc65



FROM_ASSEMBLY    = 0 ; For CH395 lib

libzp          := $D0

ptr1_resolv    := libzp
ptr2_resolv    := libzp+2

;.exportzp
ptr1           := $80
ptr2           := $82
ptr3           := $84




.org $c000

.code
; Entry point
; $c000
    jmp     network_start
; $c003
    jmp     network_start
; $c006
    jmp     network_start
; $c009
    ;jmp     _gui_network


; Must be the first command : it is launched by the kernel when Orix boots (autostart, see below)
add_command "netchk", _netchk
add_command "dig", _dig
add_command "ping", _ping
add_command "ifcfg", _ifcfg
add_command "ip", _ip
add_command "setmac", _setmac
add_command "at", _at

;.include "network_start.s"


; include ch395


; Libsocket

; .include "libsocket/include/socket.inc"
; .include "libsocket/src/bind.s"
; .include "libsocket/src/socket.s"
; .include "libsocket/src/socket_close.s"
; .include "libsocket/src/socket_send.s"
; .include "libsocket/src/socket_recv.s"
; .include "libsocket/src/socket.mac"
; .include "libsocket/src/socket_connect.mac"
; .include "libsocket/src/socket_connect_without_src_ip_and_port.mac"
; .include "libsocket/src/socket_open_test.s"

; ; libnetdb
; .include "libnetdb/src/dns_resolv_host.s"
; .include "libnetdb/src/gethostbyname.s"
; .include "libnetdb/src/netdberror.s"

str_oom:
    .asciiz "OOM"

str_no_networking:
    .byte "Network is not started",$0D,$0A,$00
; Socket

; Autostart : "AS" in $FFF1-$FFF2, the kernel launches the first command of the bank (netchk)
; before the shell (kernel : docs/autostart.md). $0000 : no autostart
NETWORK_AUTOSTART = 'A' + 'S' * 256

set_orix_vectors $01, NETWORK_AUTOSTART, "Network 2026.4"
set_cpu_vectors network_start, network_start, IRQVECTOR



; .include "commands/_curl.s"
; .include "commands/_netstat.s"
; .include "commands/_telnetd.s"
; .include "commands/_ndebug.s"
; .include "commands/_dig.s"
; .include "commands/_ifdown.s"
; .include "commands/_resvctl.s"
; .include "commands/_nc.s"
; .include "commands/_ping.s"
; .include "commands/_ip.s"
; .include "commands/_videotx.s"
; .include "commands/_netgui.s"


;.include "functions/resolver.s"
; .include "functions/ipstring_to_integer.s"
; .include "functions/is_a_host.s"
; .include "functions/atoi32.s"

; .include "config.s"

; .include "functions/_socketclose.s"


; A and Y contains ptr of ip
.proc   init_ip_sn
    sta     __modify+1
    sty     __modify+2
    ; X contains socket id
    ; Multiplicate to 4
    txa
    asl
    asl
    asl
    asl
    tay
    ldx     #$00

__modify:
    lda     $dead,x
    sta     conntrack_ip,y
    iny
    inx
    cpx     #$04 ; Length of an ip
    bne     __modify

    rts
.endproc


conntrack_ip:
    .res 4*NETWORK_MAX_SOCKET

conntrack_dest_port:
    .res NETWORK_MAX_SOCKET

conntrack_src_port:
    .res NETWORK_MAX_SOCKET

; CH395_PROTO_TYPE_TCP etc
socket_proto:
    .byte 255,255,255,255,255,255,255,255

str_socket_busy:
    .byte $0D,$0A,"Socket busy",$0D,$0A,$00

str_socket_use:
    .byte $0D,$0A,"Socket still used",$0D,$0A,0


str_space_10:
    .byte "          ",0



str_busy:
    .byte "Busy.",$0D,$0A,0

command0_str:
    .asciiz "netstat"

command1_str:
    .asciiz "curl"
command2_str:
    .asciiz "telnetd"
command3_str:
    .asciiz "ifcfg"

; Command 4

command5_str:
    .asciiz "dig"
command6_str:
    .asciiz "ifdown"

command7_str:
    .asciiz "resvctl"
command8_str:
    .asciiz "nc"
command9_str:
    .asciiz "ping"
command10_str:
    .asciiz "ip"
command11_str:
    .asciiz "v"
command12_str:
    .asciiz "netcnf"

commands_text:
    .addr command0_str
    .addr command1_str
    .addr command2_str
    .addr command3_str

    .addr command5_str
    .addr command6_str
    .addr command7_str
    .addr command8_str
    .addr command9_str
    .addr command10_str
    .addr command11_str
    .addr command12_str

; commands_address:
;     .addr _netstat
;     .addr _curl
;     .addr _telnetd
;     .addr _ifconfig
;     .addr _dig
;     .addr _ifdown
;     .addr _resvctl
;     .addr _nc
;     .addr _ping
;     .addr _ip
;     .addr _videotx
;     .addr _netgui

commands_version:
        .ASCIIZ "0.0.1"

rom_signature:
	.byte   "Network " ; Space must be present

version:
    .asciiz "v2026.4"



; ----------------------------------------------------------------------------
; Copyrights address

;     .res $FFF0-*
;     .org $FFF0
; ; $fff0
; ; $00 : empty ROM
; ; $01 : command ROM
; ; $02 : TMPFS
; ; $03 : Drivers
; ; $04 : filesystem drivers
; type_of_rom:
;     .byt $01
; ; $fff1
; parse_vector:
;         .byt $00,$00
; ; fff3
; adress_commands:
;         .addr commands_address
; ; fff5
; list_commands:
;         .addr command0_str
; ; $fff7
; number_of_commands:
;         .byt 12
; signature_address:
;         .word   rom_signature

; ; ----------------------------------------------------------------------------
; ; Version + ROM Type
; ROMDEF:
;         .addr network_start

; ; ----------------------------------------------------------------------------
; ; RESET
; rom_reset:
;         .addr   network_start
; ; ----------------------------------------------------------------------------
; ; IRQ Vector
; empty_rom_irq_vector:
;         .addr   IRQVECTOR ; from telestrat.inc (cc65)

