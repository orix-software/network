.proc _netstat
    lda     #<netstat_header
    ldy     #>netstat_header
    BRK_KERNEL XWSTR0

    ldy     #$00

@loop:
    sty     savey ; Contains current socket


    lda     savey

    jsr     _ch395_get_socket_status_sn
    cmp     #CH395_SOCKET_CLOSED
    beq     @next_socket
    stx     save
    ; display id
    lda     savey
    ldy     #$00
    ldx     #$02
    stx     DEFAFF
    BRK_KERNEL XDECIM


    ldy     savey
    lda     socket_protocol,y
    cmp     #CH395_PROTO_TYPE_TCP
    bne     @proto_xxx

    lda     #<proto_tcp
    ldy     #>proto_tcp
    BRK_KERNEL XWSTR0

   ; jmp     @estab

@proto_xxx:

    lda     #<proto_xxx
    ldy     #>proto_xxx
    BRK_KERNEL XWSTR0

@estab:

    lda     #<established_str
    ldy     #>established_str
    BRK_KERNEL XWSTR0
    

    ;lda     savey
    ;jsr     displays_socket_id

  ;  stx     save

  ;  lda     #<proto_xxx
  ;  ldy     #>proto_xxx
  ;  BRK_KERNEL XWSTR0

   ; ldx     save
;
    ;cpx     #CH395_TCP_ESTABLISHED
    ;beq     @established
    ;cmp     #CH395_TCP_CLOSED
    ;beq     @tcp_closed
    ;str_closed_tcp


;    bne     @SYN_WAIT
;@established:

 ;   lda     #<established_str
    ;ldy     #>established_str
    ;BRK_KERNEL XWSTR0   


;@proto_xxx:
    ;lda     #<proto_xxx
    ;ldy     #>proto_xxx
    ;BRK_KERNEL XWSTR0

    crlf

@SYN_WAIT:    

@next_socket:
    
    ldy     savey
    iny
    cpy     #NETWORK_MAX_SOCKET
    bne     @loop

    crlf
    rts

@tcp_closed:
    print str_closed_tcp
    jmp     @proto_xxx

save:
    .res 1   
savey:
    .res 1     
current_socket:
    .res 1    
displays_socket_id:
    ldy     #$00
    ldx     #$02
    stx     DEFAFF
    BRK_KERNEL XDECIM
    lda     #$20
    BRK_KERNEL XWR0
    rts    
.endproc

netstat_header:
    .byte "  PRO State LocalAddr ForeignAddr ",$0D,$0A,$00

established_str:
    .asciiz "ESTAB"
str_closed_tcp:
    .asciiz "CLSED"    

proto_xxx:
    .byte "XXX ",0
proto_tcp:
    .byte "TCP ",0    