
.include   "../dependencies/orix-sdk/macros/SDK.mac"
; .include   "../dependencies/orix-sdk/macros/SDK_conio.mac"
; .include   "../dependencies/orix-sdk/macros/SDK_file.mac"
; .include   "../dependencies/orix-sdk/macros/SDK_print.mac"
; .include   "../dependencies/orix-sdk/macros/SDK_memory.mac"
; .include   "../dependencies/orix-sdk/macros/SDK_mainargs.mac"
.include   "../dependencies/orix-sdk/macros/types.mac"


.include   "telestrat.inc"
.include   "fcntl.inc"
.include   "cpu.mac"
.include   "errno.inc"              ; from cc65

.macro  BRK_KERNEL   value
        .byte $00,value
.endmacro

FROM_ASSEMBLY    = 0 ; For CH395 lib

libzp          := $D0

ptr1_resolv    := libzp
ptr2_resolv    := libzp+2
userzp         := $80
;.exportzp
ptr1           := $80
ptr2           := $82
ptr3           := $84

NETWORK_NUMBER_OF_TRY_FOR_STACK_INIT = 255
NETWORK_NUMBER_OF_TRY_FOR_CABLE = 255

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


.include "network_start.s"


; include ch395

.include "../dependencies/ch395-lib/src/6502/_ch395_check_exist.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_ic_ver.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_phy_status.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_init.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_cmd_status.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_reset_all.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_dhcp_enable.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_glob_int_status.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_ip_inf.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_mac_adress.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_set_proto_type_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_set_ip_addr_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_set_sour_port_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_set_des_port_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_open_socket_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_tcp_connect_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_tcp_listen_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_write_send_buf_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_recv_len_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_read_recv_buf_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_close_socket_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_clear_recv_buf_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_dhcp_status.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_remot_ipp_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_set_fun_para.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_tcp_disconnect_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_set_ipraw_pro_sn.s"


; Libsocket

.include "libsocket/include/socket.inc"
.include "libsocket/src/bind.s"
.include "libsocket/src/socket.s"
.include "libsocket/src/socket_close.s"
.include "libsocket/src/socket_send.s"
.include "libsocket/src/socket_recv.s"
.include "libsocket/src/socket.mac"
.include "libsocket/src/socket_connect.mac"
.include "libsocket/src/socket_connect_without_src_ip_and_port.mac"
.include "libsocket/src/socket_open_test.s"

; libnetdb
.include "libnetdb/src/dns_resolv_host.s"
.include "libnetdb/src/gethostbyname.s"
.include "libnetdb/src/netdberror.s"

str_oom:
    .asciiz "OOM"

str_no_networking:
    .byte "Network is not started",$0D,$0A,$00
; Socket
.include "../dependencies/ch395-lib/src/6502/_ch395_get_int_status_sn.s"
.include "../dependencies/ch395-lib/src/6502/_ch395_get_socket_status_sn.s"

.include "commands/_curl.s"
.include "commands/_netstat.s"
.include "commands/_telnetd.s"
.include "commands/_ifconfig.s"
.include "commands/_ndebug.s"
.include "commands/_dig.s"
.include "commands/_ifdown.s"
.include "commands/_resvctl.s"
.include "commands/_nc.s"
.include "commands/_ping.s"
.include "commands/_ip.s"
.include "commands/_videotx.s"
.include "commands/_netgui.s"


;.include "functions/resolver.s"
.include "functions/ipstring_to_integer.s"
.include "functions/is_a_host.s"
.include "functions/atoi32.s"

.include "config.s"

.include "functions/_socketclose.s"


.proc init_bank
    ldx     #$00
    lda     #$00

@loop:
    sta     socket_state,x
    sta     socket_protocol,x
    inx
    cpx     #NETWORK_MAX_SOCKET
    bne     @loop
    rts
.endproc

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

str_starting_network:
    .byte $0D,$0A,"Starting network ",0

str_space_20:
    .byte "                    ",0

str_space_10:
    .byte "          ",0

str_space_7:
    .byte "       ",0

str_starting_dhcp:
    .byte "Starting DHCP",0

str_checking_cable:
    .byte "Checking cable",0

str_chip_network_not_found:
    .byte "Network chip not found ...",$0D,$0A,0

str_cable_disconnected:
    .byte $0D,$0A,"Error : Cable disconnected ...",$0D,$0A,0

str_impossible_to_start_stack:
    .byte "Error : Impossible to start stack ...",$0D,$0A,0

str_ok:
   .byte $82,"[OK]",0

str_nok:
   .byte $81,"[FAILED]",0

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

commands_address:
    .addr _netstat
    .addr _curl
    .addr _telnetd
    .addr _ifconfig
    .addr _dig
    .addr _ifdown
    .addr _resvctl
    .addr _nc
    .addr _ping
    .addr _ip
    .addr _videotx
    .addr _netgui

commands_version:
        .ASCIIZ "0.0.1"

rom_signature:
	.byte   "Network " ; Space must be present

version:
    .asciiz "v2023.4"

; ----------------------------------------------------------------------------
; Copyrights address

        .res $FFF0-*
        .org $FFF0
; $fff0
; $00 : empty ROM
; $01 : command ROM
; $02 : TMPFS
; $03 : Drivers
; $04 : filesystem drivers
type_of_rom:
    .byt $01
; $fff1
parse_vector:
        .byt $00,$00
; fff3
adress_commands:
        .addr commands_address
; fff5
list_commands:
        .addr command0_str
; $fff7
number_of_commands:
        .byt 12
signature_address:
        .word   rom_signature

; ----------------------------------------------------------------------------
; Version + ROM Type
ROMDEF:
        .addr network_start

; ----------------------------------------------------------------------------
; RESET
rom_reset:
        .addr   network_start
; ----------------------------------------------------------------------------
; IRQ Vector
empty_rom_irq_vector:
        .addr   IRQVECTOR ; from telestrat.inc (cc65)

