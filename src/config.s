.export ip_str
.export stack_ip_started_flag



.export str_space_7

.export str_starting_network

str_starting_network:
    .byte $0D,$0A,"Starting network ",0



str_space_7:
    .byte "       ",0



dns1:
    ;.byte 192,168,8,199
    .byte  192,168,1,77

get_dns_from_dhcp:
    .byte 0
; Vars

mac_address_str:
    .res 6

ip_str:
    .res 21,0

stack_ip_started_flag:
    .byte 0
