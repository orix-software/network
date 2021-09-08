.proc _netstat
    lda     #<netstat_header
    ldy     #>netstat_header
    BRK_KERNEL XWSTR0

    ldy     #$00
    
@loop:
    sty     savey ; Contains current socket
    tya
    
    jsr     _ch395_get_socket_status_sn
    cmp     #CH395_SOCKET_CLOSED
    beq     @next_socket    

    stx     save

    lda     #<proto_xxx
    ldy     #>proto_xxx
    BRK_KERNEL XWSTR0

    ldx     save

    cpx     #CH395_TCP_ESTABLISHED
    beq     @established
    bne     @SYN_WAIT
@established:
    ldy     savey
    lda     socket_proto,y
    cmp     CH395_PROTO_TYPE_TCP
    bne     @proto_xxx
    
    lda     #<proto_tcp
    ldy     #>proto_tcp
    BRK_KERNEL XWSTR0

    lda     #<established_str
    ldy     #>established_str
    BRK_KERNEL XWSTR0
    

@proto_xxx:    
    lda     #<proto_xxx
    ldy     #>proto_xxx
    BRK_KERNEL XWSTR0
@SYN_WAIT:    

@next_socket:
    ldy     savey
    iny
    cpy     #CH395_NUMBER_MAX_SOCKET
    bne     @loop

    rts
save:
    .res 1   
savey:
    .res 1     
current_socket:
    .res 1    
.endproc

netstat_header:
    .byte "PRO State LocalAddr ForeignAddr ",$0D,$0A,$00

established_str:
    .asciiz "ESTABLISHED"

proto_xxx:
    .byte "XXX ",0
proto_tcp:
    .byte "TCP ",0    