.export _resolver


; A & X string

.proc _resolver

    ; Close socket
    lda     #CH395_SOCKET1 ; socket 0
    jsr     _ch395_close_socket_sn

    lda     #CH395_SOCKET1 ; socket 0
    jsr     _ch395_clear_recv_buf_sn

; unsigned char socket(unsigned char domain, unsigned char type, unsigned char protocol);
; protocol : A 
; type : X
; domain : Y
;     socket(AF_INET, SOCK_STREAM, 0);


; unsigned char socket(unsigned char domain, unsigned char type, unsigned char protocol);
; protocol : A 
; type : X
; domain : Y
; 
    lda     #$00
    ldx     #SOCK_STREAM
    ldy     #AF_INET
    jsr     _socket
    cmp	    #INVALID_SOCKET
    bne     @continue
    jmp     @error
@continue:    
    sta     socket_id

; A & Y sin
; X socket
    ldy     #_SIN::sin_addr
@loop_sin_addr:    
    lda     ip_to_reach_dns,x
    sta     sin,y
    iny
    inx
    cpx     #$04
    bne     @loop_sin_addr

    ldy     #_SIN::sin_port
    lda     #53 ; DNS udp
    sta     sin,y

    ldy     #_SIN::sin_family
    lda     #AF_INET
    sta     sin,y

    lda     #<sin
    ldy     #>sin
    ldx     socket_id
    jsr     _connect


    lda     #CH395_SOCKET1 ; socket 0
    ldx     #>header
    stx     ptr1+1
    ldx     #<header
    stx     ptr1
    ldy     #<26
    ldx     #>26
    jsr     _ch395_write_send_buf_sn


    ;lda     #'O'
    ;BRK_KERNEL XWR0

@waiting_for_output:
    lda     #CH395_SOCKET1 ; socket 0
    jsr     _ch395_get_int_status_sn   
    ;pha
    ;ldx     #$02
    ;stx     DEFAFF
    ;ldy     #$00
    ;BRK_KERNEL XDECIM
    ;BRK_KERNEL XCRLF
    ;pla   
    and     #CH395_SINT_STAT_SEND_OK
    cmp     #CH395_SINT_STAT_SEND_OK
    bne     @waiting_for_output

;@waiting_for_output2:
    ;lda     #CH395_SOCKET1 ; socket 0
    ;jsr     _ch395_get_int_status_sn   
    ;pha
    ;ldx     #$02
    ;stx     DEFAFF
    ;ldy     #$00
    ;BRK_KERNEL XDECIM
    ;BRK_KERNEL XCRLF
    ;pla   
    ;and     #CH395_SINT_STAT_RECV
    ;cmp     #CH395_SINT_STAT_RECV
    ;bne     @waiting_for_output2


@read_bytes_test:
    lda     #CH395_SOCKET1 ; socket 0
    jsr     _ch395_get_recv_len_sn
    
    cmp     #$00
    bne     @store
    cpx     #$00
    bne     @store
  ;  jmp     @exit_get


@store:
    sta     length_receveived
    stx     length_receveived+1

    ;lda     #'='
    ;BRK_KERNEL XWR0

   ; print   @str_bytes_from_CH395
    ;ldy     length_receveived+1
    ;lda     length_receveived
    ;ldx     #$03
    ;stx     DEFAFF
    
    ;BRK_KERNEL XDECIM
    ;BRK_KERNEL XCRLF
    ; Read buffer
    lda     #<buffer
    sta     ptr1
    lda     #>buffer
    sta     ptr1+1

    ldx     length_receveived+1
    ldy     length_receveived


    

    lda     #CH395_SOCKET1 ; socket 0
    jsr     _ch395_read_recv_buf_sn

    ;lda     #'#'
    ;BRK_KERNEL XWR0
     ; Now displays
    ldx     #$00
@L12:    
    lda     buffer,x
    ldy     #$00
    BRK_KERNEL XDECIM
    inx
    cpx     #20

@exit_get:
    
    lda     socket_id
    jsr     _socketclose
    rts
@error:
    rts    

header:
    .byte $AA,$AA ;- ID
    .byte $01,$00  ;- Query parameters
    .byte $00,$01  ;- Number of questions
    .byte $00,$00  ;- Number of answers
    .byte $00,$00  ;- Number of authority records
    .byte $00,$00  ;- Number of additional records
query:
    .byte $04 ;- 'example' has length 7, e
    .byte "oric"
    .byte $03
    .byte "org" 
    .byte $00    ;- zero byte to end the QNAME
    .byte $00,$01 ;- QTYPE
    .byte $00,$01 ;- QCLASS    

length_receveived:
    .res 2
buffer:
    .res 256
sin:
    .tag    _SIN
ip_to_reach_dns:
    .byte 80,10,246,2
socket_id:
    .res 1        
.endproc

