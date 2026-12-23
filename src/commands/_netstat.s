.import ch395_get_remot_ipp_sn
.import ch395_get_socket_status_sn

.proc _netstat
    print   netstat_header

    ldy     #$00

@loop:
    sty     savey ; Contains current socket

    lda     savey                        ; Get socket
    jsr     ch395_get_socket_status_sn  ; Get Socket status
    cmp     #CH395_SOCKET_CLOSED
    beq     @next_socket
    stx     save                         ; save tcp state
    ; display id

    lda     savey
    ldy     #$00
    print_int  ,2, 2 ; an arg is skipped because the number is from register

    ldy     savey
    lda     socket_protocol,y
    cmp     #SOCK_STREAM
    beq     @proto_tcp
    cmp     #SOCK_DGRAM
    beq     @proto_udp
    cmp     #SOCK_RAW
    beq     @proto_icmp

    print   proto_unknown
    jmp	    @established

@proto_icmp:
    print   proto_icmp
    jmp	    @established

@proto_udp:
    print   proto_udp
    jmp	    @established

@proto_tcp:
    print   proto_tcp

@established:
    print   established_str
    print   #' '

    lda     savey
    ldx     #<ip_dest
    ldy     #>ip_dest
    jsr     ch395_get_remot_ipp_sn
    jsr     @display_ip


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
    rts

@display_ip:
    lda     ip_dest
    ldy     #$00
    print_int ,2,2
    print   #'.'

    lda     ip_dest+1
    ldy     #$00
    print_int , 2, 2
    print   #'.'

    lda     ip_dest+2
    ldy     #$00
    print_int ,2, 2
    print   #'.'

    lda     ip_dest+3
    ldy     #$00
    print_int ,2, 2
    rts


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

ip_dest:
    .res 10

established_str:
    .asciiz "ESTAB"

str_closed_tcp:
    .asciiz "CLSED"

proto_tcp:
    .byte " TCP ",0

proto_icmp:
    .byte " ICM ",0

proto_udp:
    .byte " UDP ",0

proto_unknown:
    .byte " UKN ",0
