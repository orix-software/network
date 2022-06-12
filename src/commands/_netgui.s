NETGUI_POSITION_TWILIGHTE_SETUP=($bb80+7*40+1)
NETGUI_POSITION_COMMAND_LINE=($bb80+4*40+1)

FROM_TWILIGHTE_SETUP = 0
FROM_COMMAND_LINE    = 1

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
    .byte $14,"|               NETGUI                |"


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
    cmp     #FROM_COMMAND_LINE
    beq     @command_line
    lda     #<NETGUI_POSITION_TWILIGHTE_SETUP
    sta     RESB

    lda     #>NETGUI_POSITION_TWILIGHTE_SETUP
    sta     RESB+1

    jmp     display_infos

@command_line:
    lda     #<NETGUI_POSITION_COMMAND_LINE
    sta     RESB

    lda     #>NETGUI_POSITION_COMMAND_LINE
    sta     RESB+1

display_infos:
    lda     #<str_dhcp
    ldy     #>str_dhcp
    jsr     printToFirmDisplay


    lda     #<check_box
    sta     RES
    lda     #>check_box
    sta     RES+1

    jsr     print_param



; Display IP

    jsr     update_pos_gui

    lda     #<str_IP
    ldy     #>str_IP
    jsr     printToFirmDisplay

    jsr     displayParamBinToStr


    jsr     update_pos_gui

    lda     #<str_gateway
    ldy     #>str_gateway
    jsr     printToFirmDisplay
    jsr     update_pos_gui

    lda     #<str_dns_server
    ldy     #>str_dns_server
    jsr     printToFirmDisplay
    jsr     update_pos_gui

    lda     #<str_mac_adress
    ldy     #>str_mac_adress
    jsr     printToFirmDisplay
    jsr     update_pos_gui

    ldx     #$00
    lda     mac_address_str,x
    BRK_KERNEL XHEXA
    ;sta
    ;BRK_KERNEL XWR0
    tya
    ;BRK_KERNEL XWR0



    rts



displayParamBinToStr:
    iny
    lda     RESB+1
    sta     TR5+1


    lda     RESB
    sta     save_RESB
    sta     TR5
    tya
    adc     TR5
    bcc     noinc2
    inc     TR5+1
noinc2:
    sta     TR5
    sta     save_RESB

    lda     TR5+1
    sta     save_RESB+1

    ldx     #$00
@L1:
    stx     saveX

    lda     #$20
    sta     DEFAFF


    ldy     #$00

    lda     ip_str,x
    ldx     #$01
    BRK_KERNEL XBINDX

    ldx     saveX
    inx

    cpx     #4
    beq     @out

    php
    lda     #'.'
    ;sta     (RESB),y
    plp

    bne     @L1
@out:
    rts
save_RESB:
    .res 1

print_param:
    iny
    sty     TR0

    ldy     #$00
read_param:
    sty     TR1
    lda     (RES),y
    beq     exit_param
    ldy     TR0
    inc     TR0
    sta     (RESB),y
    ldy     TR1
    iny
    bne     read_param

exit_param:

    rts


printToFirmDisplay:
    sta     RES
    sty     RES+1

    ldy     #$00
L1:
    lda     (RES),y
    beq     out
    sta     (RESB),y
    iny
    bne     L1
out:
    ; Return pos and Y
    rts

update_pos_gui:
    lda     RESB
    clc
    adc     #$28
    bcc     no_inc
    inc     RESB+1
no_inc:
    sta     RESB
    rts

check_box:
    .asciiz "Yes"

str_dhcp:
    .asciiz "DHCP        :"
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



