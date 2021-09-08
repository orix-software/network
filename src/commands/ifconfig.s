.proc _ifconfig

    lda     stack_ip_started_flag
    beq     @no_interfaces

    lda     #<ifconfig_header
    ldy     #>ifconfig_header
    BRK_KERNEL XWSTR0
    
    lda     #<mac_address_str
    ldx     #>mac_address_str
    jsr     _ch395_get_mac_adress


    ldx     #$00
    ;stx     saveX
@L2:
    ;ldx     saveX
    
    
    lda     mac_address_str,x
    BRK_KERNEL XHEXA
    BRK_KERNEL XWR0
    tya
    BRK_KERNEL XWR0
    
    
    
    inx
    cpx     #6
    beq     @out2
    php
    lda     #':'
    BRK_KERNEL XWR0
    plp
    
    bne     @L2

@out2:
    BRK_KERNEL XCRLF

    lda     #<ifconfig_inet
    ldy     #>ifconfig_inet
    BRK_KERNEL XWSTR0
    


    ;lda     #<ip_str
    ;ldx     #>ip_str
    ;jsr     _ch395_get_ip_inf

    ldx     #$00
@L1:    
    stx     saveX
   
    
    lda     ip_str,x
    ldy     #$00
    ldx     #$01
    BRK_KERNEL XDECIM
    
    ldx     saveX
    inx

    cpx     #4
    beq     @out
    
    php
    lda     #'.'
    BRK_KERNEL XWR0
    plp
    
    bne     @L1
@out:

    BRK_KERNEL XCRLF


    lda     #<ifconfig_mask
    ldy     #>ifconfig_mask
    BRK_KERNEL XWSTR0


    ldx     #$08
@L3:    
    stx     saveX
   
    
    lda     ip_str,x
    ldy     #$00
    ldx     #$01
    BRK_KERNEL XDECIM
    
    ldx     saveX
    inx

    cpx     #12
    beq     @out3
    
    php
    lda     #'.'
    BRK_KERNEL XWR0
    plp
    
    bne     @L3
@out3:

    BRK_KERNEL XCRLF    


    rts
@no_interfaces:
    lda     #<ifconfig_no_interface
    ldy     #>ifconfig_no_interface
    BRK_KERNEL XWSTR0
    rts
saveX:
    .res 1    
.endproc

ifconfig_header:
    .byte "eth0 HWADDR ",$00
ifconfig_inet:
    .byte "     INET ADDR: ",$00    
ifconfig_mask:
    .byte "     INET MASK: ",$00        
ifconfig_no_interface:
    .byte "No interfaces",$0D,$0A,$00
