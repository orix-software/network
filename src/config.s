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
