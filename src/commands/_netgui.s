NETGUI_POSITION_TWILIGHTE_SETUP = ($bb80+7*40+1)
NETGUI_POSITION_COMMAND_LINE    = ($bb80+4*40+1)

FROM_TWILIGHTE_SETUP = 0
FROM_COMMAND_LINE    = 1

.import ch395_get_mac_adress

.proc _netgui
    jsr     _clrscr_text
    jsr     _netgui_title

    lda     #FROM_COMMAND_LINE
    jsr     _netgui_config
    rts
.endproc

.proc       _netgui_title

    ldx     #$00
@L1:
    lda     str_line,x
    sta     $bb80,x
    sta     $bb80+40*2,x

    lda     str_title,x
    sta     $bb80+40*1,x

    inx
    cpx     #40
    bne     @L1
    rts

str_line:
    .byte $14,"+-------------------------------------+"

str_title:
    .byte $14,"|               NETCNF                |"

.endproc

.proc _clrscr_text
;BRK_KERNEL XSCRNE ; and text
	lda		#' '
	ldx		#$00
@L1:
	sta		$bb80,x
	sta		$bb80+256,x
	sta		$bb80+512,x
	sta		$bb80+512+256,x
	inx
	bne		@L1
    rts
.endproc

.proc _netgui_config

    netgui_savey  := userzp+16   ; unsigned char netgui_savey
    netgui_savey2 := userzp+17   ; unsigned char netgui_savey2
    netgui_savex  := userzp+18   ; unsigned char netgui_savex

    cmp     #FROM_COMMAND_LINE
    beq     @command_line
    lda     #<NETGUI_POSITION_TWILIGHTE_SETUP
    sta     HRS2

    lda     #>NETGUI_POSITION_TWILIGHTE_SETUP
    sta     HRS2+1

    jmp     display_infos

@command_line:
    lda     #<NETGUI_POSITION_COMMAND_LINE
    sta     HRS2

    lda     #>NETGUI_POSITION_COMMAND_LINE
    sta     HRS2+1

display_infos:
    lda     #<str_dhcp
    ldy     #>str_dhcp
    jsr     printToFirmDisplay


    lda     #<check_box
    sta     HRS1
    lda     #>check_box
    sta     HRS1+1
    ldy     #13
    jsr     print_param



; Display IP

    jsr     update_pos_gui

    lda     #<str_IP
    ldy     #>str_IP
    jsr     printToFirmDisplay

    lda     #<ip_str
    ldx     #>ip_str

    jsr     displayParamBinToStr


    jsr     update_pos_gui

    lda     #<str_gateway
    ldy     #>str_gateway
    jsr     printToFirmDisplay

    lda     #<(ip_str+4) ; gw
    ldx     #>(ip_str+4) ; gw

    jsr     displayParamBinToStr

    jsr     update_pos_gui

    lda     #<str_dns_from_dhcp
    ldy     #>str_dns_from_dhcp
    jsr     printToFirmDisplay

    jsr     update_pos_gui

    lda     #<str_dns_server
    ldy     #>str_dns_server
    jsr     printToFirmDisplay



    lda     #<dns1
    ldx     #>dns1

    jsr     displayParamBinToStr

    jsr     update_pos_gui

    lda     #<str_mac_adress
    ldy     #>str_mac_adress
    jsr     printToFirmDisplay

    sty     netgui_savey

    lda     #<mac_address_str
    ldx     #>mac_address_str
    jsr     ch395_get_mac_adress

    ldy     netgui_savey

    ldx     #$00
loop_macaddress:
    stx     netgui_savex
    lda     mac_address_str,x
    iny
    sty     netgui_savey
    BRK_KERNEL XHEXA
    sty     netgui_savey2

    ldy     netgui_savey
    sta     (HRS2),y

    lda     netgui_savey2
    iny
    sta     (HRS2),y
    ldx     netgui_savex
    inx
    cpx     #$06
    beq     skip_double_dot
    lda     #':'
    iny
    sta     (HRS2),y
skip_double_dot:
    cpx     #$06
    bne     loop_macaddress


    jsr     update_pos_gui

    cgetc   RES

    rts

displayParamBinToStr:
    stx     ip_to_read+2
    sta     ip_to_read+1
    iny
    lda     HRS2+1
    sta     TR5+1

    lda     HRS2
    sta     save_HRS2
    sta     TR5
    tya
    adc     TR5
    bcc     noinc2
    inc     TR5+1

noinc2:
    sta     TR5
    sta     save_HRS2

    lda     TR5+1
    sta     save_HRS2+1

    ldx     #$00
L1:
    stx     saveX

    lda     #$20
    sta     DEFAFF


    ldy     #$00
ip_to_read:
    lda     ip_str,x
    ldx     #$01
    BRK_KERNEL XBINDX ; Y contains the length

    iny
    tya
    clc
    adc     TR5
    bcc     @do_not_inc_3
    inc     TR5

@do_not_inc_3:
    sta     TR5

    ldx     saveX
    cpx     #$03
    beq     @do_not_place_dot
    lda     #'.'
    ldy     #$00
    sta     (TR5),y

    inc     TR5
    bne     @do_not_inc_4
    inc     TR5+1
@do_not_inc_4:

@do_not_place_dot:
    ldx     saveX

    inx

    cpx     #$04
    beq     @out

    bne     L1
@out:
    rts

save_HRS2:
    .res 1

print_param:
    iny
    sty     TR0

    ldy     #$00
read_param:
    sty     TR1
    lda     (HRS1),y
    beq     exit_param
    ldy     TR0
    inc     TR0
    sta     (HRS2),y
    ldy     TR1
    iny
    bne     read_param

exit_param:
    rts

printToFirmDisplay:
    sta     HRS1
    sty     HRS1+1

    ldy     #$00
L2:
    lda     (HRS1),y
    beq     out
    sta     (HRS2),y
    iny
    bne     L2
out:
    ; Return pos and Y
    rts

update_pos_gui:
    lda     HRS2
    clc
    adc     #$28
    bcc     no_inc
    inc     HRS2+1

no_inc:
    sta     HRS2
    rts

check_box:
    .asciiz "Yes"

str_dhcp:
    .asciiz "DHCP        :"

str_dns_from_dhcp:
    .asciiz "Dns From DHCP :"

str_IP:
    .asciiz "IP          :"

str_dns_server:
    .asciiz "Dns server  :"

str_gateway:
    .asciiz "Gateway     :"

str_mac_adress:
    .asciiz "Mac address :"

saveX:
    .res 1
.endproc



